"""Логика сервисного сбора.

Сервисный сбор может работать в трёх режимах (хранится в таблице
``settings``, ключ ``service_fee_mode``):

- ``waiter``  — сбор начисляется ТОЛЬКО на карточку официанта,
                в кассу не попадает (default, прежнее поведение).
- ``cash``    — сбор идёт ТОЛЬКО в кассу, на сотрудника не
                начисляется. Используется заведениями, которые берут
                сервис как наценку «в свою пользу».
- ``both``    — сбор идёт И в кассу, И регистрируется на карточке
                сотрудника. Хозяин потом сам выплачивает официанту
                из кассы и заносит как расход. В отчётах сбор
                показывается ОДИН раз — как часть кассовой выручки,
                чтобы не было двойного учёта.

Включение/выключение сбора регулируется ключом ``service_fee_enabled``
(``"1"``/``"0"``). Процент — ``service_fee_percent`` (``"10"`` по
умолчанию).

При создании ``FinanceTransaction`` категории ``service_fee`` мы
помечаем её через префикс в ``comment``:

- ``[on_cash]`` — сбор реально лежит в кассе (режимы ``cash``/``both``).
                  Cash-flow отчёты включают его в доход.
- ``[off_cash]`` — сбор идёт мимо кассы напрямую официанту (режим
                  ``waiter``). Cash-flow отчёты пропускают его.

Старые транзакции без префикса считаются ``off_cash`` (так
работала система до введения режимов).
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Optional

from sqlalchemy.orm import Session

from models import Settings


VALID_MODES = ("waiter", "cash", "both")
DEFAULT_MODE = "waiter"
DEFAULT_PERCENT = 10.0

ON_CASH_PREFIX = "[on_cash]"
OFF_CASH_PREFIX = "[off_cash]"


@dataclass(frozen=True)
class ServiceFeeConfig:
    enabled: bool
    mode: str  # one of VALID_MODES
    percent: float

    @property
    def goes_to_cash(self) -> bool:
        return self.enabled and self.mode in ("cash", "both")

    @property
    def accrues_to_waiter(self) -> bool:
        return self.enabled and self.mode in ("waiter", "both")

    def comment_prefix(self) -> str:
        return ON_CASH_PREFIX if self.goes_to_cash else OFF_CASH_PREFIX


def _read_setting(db: Session, key: str) -> Optional[str]:
    row = db.query(Settings).filter(Settings.key == key).first()
    return row.value if row else None


def load_config(db: Session) -> ServiceFeeConfig:
    enabled_raw = _read_setting(db, "service_fee_enabled")
    # По умолчанию сбор включён (исторически он всегда применялся).
    enabled = enabled_raw is None or str(enabled_raw).strip() in ("1", "true", "True", "yes")

    mode = (_read_setting(db, "service_fee_mode") or DEFAULT_MODE).strip().lower()
    if mode not in VALID_MODES:
        mode = DEFAULT_MODE

    pct_raw = _read_setting(db, "service_fee_percent")
    try:
        percent = float(pct_raw) if pct_raw is not None else DEFAULT_PERCENT
    except (TypeError, ValueError):
        percent = DEFAULT_PERCENT

    return ServiceFeeConfig(enabled=enabled, mode=mode, percent=percent)


def is_on_cash_transaction(comment: Optional[str]) -> bool:
    """Возвращает True, если FT категории ``service_fee`` относится
    к режимам, в которых сбор лежит в кассе.

    Старые транзакции без префикса считаются ``off_cash``."""
    if not comment:
        return False
    return comment.lstrip().startswith(ON_CASH_PREFIX)
