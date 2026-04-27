/// Все пользовательские строки приложения — только русский язык.
class L {
  static const appName = 'CafeOS POS';

  // Общие
  static const ok = 'OK';
  static const cancel = 'Отмена';
  static const save = 'Сохранить';
  static const delete = 'Удалить';
  static const edit = 'Изменить';
  static const add = 'Добавить';
  static const close = 'Закрыть';
  static const refresh = 'Обновить';
  static const confirm = 'Подтвердить';
  static const yes = 'Да';
  static const no = 'Нет';
  static const error = 'Ошибка';
  static const success = 'Успех';
  static const loading = 'Загрузка...';
  static const empty = 'Ничего не найдено';

  // Авторизация
  static const login = 'Вход';
  static const logout = 'Выход';
  static const username = 'Логин';
  static const password = 'Пароль';
  static const server = 'Сервер';
  static const serverIp = 'IP адрес сервера';
  static const serverPort = 'Порт';
  static const terminal = 'Терминал';
  static const signIn = 'Войти';
  static const invalidCredentials = 'Неверный логин или пароль';
  static const noConnection = 'Нет подключения к серверу';

  // Главное меню (навигация)
  static const navMenu = 'Меню';
  static const navOrders = 'Заказы';
  static const navCloseOrder = 'Закрыть заказ';
  static const navCashDrawer = 'Касса';
  static const navAdmin = 'Админ';
  static const navDashboard = 'Дашборд';
  static const navTables = 'Столы';
  static const navDebts = 'Долги';
  static const navMenuMgmt = 'Управление меню';
  static const navStaff = 'Персонал';
  static const navReport = 'Отчёт';
  static const navStock = 'Склад';
  static const navCalc = 'Калькуляция';
  static const navExpenses = 'Расходы';
  static const navFinance = 'Финансы';
  static const navSettings = 'Настройки';
  static const navPromotions = 'Акции';

  // POS
  static const all = 'Все';
  static const searchMenu = 'Поиск по меню...';
  static const dineIn = 'В зале';
  static const takeaway = 'На вынос';
  static const waiter = 'Сотрудник';
  static const selectWaiter = 'Выберите официанта';
  static const selectTable = 'Выберите стол';
  static const table = 'Стол';
  static const noTable = 'Без стола';
  static const subtotal = 'Подытог';
  static const discount = 'Скидка';
  static const serviceFee = 'Сервисный сбор';
  static const total = 'ИТОГО';
  static const payCash = 'Налично';
  static const payCard = 'Картой';
  static const payDebt = 'В долг';
  static const payFree = 'Бесплатно';
  static const hold = 'Отложить';
  static const clientName = 'Имя клиента';
  static const clientPhone = 'Телефон';
  static const comment = 'Комментарий';
  static const birthday = 'День рождения';

  // Оплата
  static const enterAmount = 'Введите сумму';
  static const received = 'Получено';
  static const change = 'Сдача';
  static const payment = 'Оплата';

  // Касса
  static const cashbox = 'Касса';
  static const cashboxOpen = 'Открыть кассу';
  static const cashboxClose = 'Закрыть кассу';
  static const cashboxStatus = 'Статус кассы';
  static const openingCash = 'Наличные на начало смены';
  static const closingCash = 'Наличные на конец смены';
  static const cashboxIsOpen = 'Касса открыта';
  static const cashboxIsClosed = 'Касса закрыта';

  // Заказы
  static const orderStatusNew = 'Новый';
  static const orderStatusCooking = 'Готовится';
  static const orderStatusReady = 'Готов';
  static const orderStatusPaid = 'Оплачен';
  static const orderStatusDebt = 'В долг';
  static const orderStatusFree = 'Бесплатно';
  static const orderStatusCancelled = 'Отменён';

  // Сотрудники
  static const fullName = 'ФИО';
  static const role = 'Роль';
  static const phone = 'Телефон';
  static const permissions = 'Права доступа';
  static const position = 'Должность';
  static const createEmployee = 'Создать сотрудника';

  // Роли
  static const roleAdmin = 'Администратор';
  static const roleManager = 'Менеджер';
  static const roleWaiter = 'Официант';

  // Онлайн
  static const online = 'Онлайн';
}
