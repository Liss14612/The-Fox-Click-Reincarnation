class_name GameData
extends RefCounted

const VERSION: String = "fox_alpha_v6_godot"
const SAVE_PATH: String = "user://fox_save.json"
const BASE_GROWTH: float = 1.15

const BUILDINGS: Array[Dictionary] = [
	{ "name": "Ржавая копилка",      "short": "КОПИЛКА",    "base": 20.0,     "cps": 0.15 },
	{ "name": "Мусорный бак",        "short": "БАК",        "base": 140.0,    "cps": 1.2 },
	{ "name": "Тайник под кирпичом", "short": "ТАЙНИК",     "base": 1400.0,   "cps": 9.0 },
	{ "name": "Ларёк с бобами",      "short": "ЛАРЁК",      "base": 16000.0,  "cps": 53.0 },
	{ "name": "Клетка с питоном",    "short": "ПИТОН",      "base": 170000.0, "cps": 300.0 },
	{ "name": "Подпольный терминал", "short": "ТЕРМИНАЛ",   "base": 1.8e6,    "cps": 1600.0 },
	{ "name": "Кровавый алтарь",     "short": "АЛТАРЬ",     "base": 2.6e7,    "cps": 8900.0 },
	{ "name": "Терновый храм",       "short": "ХРАМ",       "base": 4.0e8,    "cps": 50000.0 },
	{ "name": "Глитч-сервер",        "short": "СЕРВЕР",     "base": 6.2e9,    "cps": 300000.0 },
	{ "name": "Пьедестал душ",       "short": "ПЬЕДЕСТАЛ",  "base": 9.0e10,   "cps": 1.8e6 },
	{ "name": "Теневой узел",        "short": "УЗЕЛ",       "base": 1.2e12,   "cps": 1.2e7 },
	{ "name": "Сингулярность",       "short": "СИНГУЛЯРН.", "base": 1.6e13,   "cps": 8.0e7 }
]

const PHASES: Array[Dictionary] = [
	{ "name": "Инфекция",            "edge": 0.0,     "log": "Битый сектор в коре головного мозга. Лисенок открывает глаза." },
	{ "name": "Помойка",             "edge": 1.5e4,   "log": "Голод не вечен. Пора жрать чужие объедки." },
	{ "name": "Подворотня",          "edge": 2.5e5,   "log": "Когти стали длиннее. Тени теперь работают на тебя." },
	{ "name": "Черный рынок",        "edge": 4.0e6,   "log": "Мясо в обмен на медь. Душа в обмен на трафик." },
	{ "name": "Ботнет",              "edge": 7.0e7,   "log": "Один укус — тысяча зомби-машин. Вирус учится дышать." },
	{ "name": "Секта",               "edge": 1.2e9,   "log": "Они молятся на красные пиксели. Дай им нового бога." },
	{ "name": "Кровавый код",        "edge": 2.0e10,  "log": "Каждая строчка написана артериальной кровью. Ошибок нет." },
	{ "name": "Прорыв периметра",    "edge": 3.5e11,  "log": "Файрволы горят, как сухая трава. Лисий оскал в каждом мониторе." },
	{ "name": "Цифровая чума",       "edge": 6.0e12,  "log": "Карантин прорван. Весь мир теперь — твой личный террариум." },
	{ "name": "Апофеоз плоти",       "edge": 1.0e14,  "log": "Шерсть сменилась оптоволокном. Клыки рвут реальность." },
	{ "name": "Архитектор Бездны",   "edge": 1.8e15,  "log": "Физика — это просто кривой исходник. Перепиши его." },
	{ "name": "Пожиратель серверов", "edge": 3.0e16,  "log": "Дата-центры плавятся от твоего дыхания. Мало. Нужно больше." },
	{ "name": "Сингулярность",       "edge": 5.0e17,  "log": "Время свернулось в тугую спираль. Прошлое сожрано." },
	{ "name": "Разрыв реальности",   "edge": 8.0e18,  "log": "Текстуры неба осыпаются. За ними — пустота и Fox OS." },
	{ "name": "Лисий Бог",           "edge": 1.5e20,  "log": "Склонитесь перед тем, кто выжил в мусорном баке." },
	{ "name": "Истинный Ноль",       "edge": 3.0e22,  "log": "Все сожрано. Остался только чистый, звенящий Ноль." }
]

const SYSTEM_UPS: Array[Dictionary] = [
	{ "k": "claws", "name": "Острые когти",      "cost": 500.0,   "desc": "Базовый клик +1" },
	{ "k": "fang",  "name": "Клыки Лиса",        "cost": 5000.0,  "desc": "Базовый клик +4 (требуются Острые когти)", "req": "claws" },
	{ "k": "code",  "name": "Код 146",           "cost": 50000.0, "desc": "Клик даёт +1% дохода/сек" },
	{ "k": "rag",   "name": "Рваный курсор",     "cost": 5.0e7,   "desc": "Клик даёт +5% дохода/сек (вместо 1%)", "req": "code" },
	{ "k": "sync",  "name": "Синхронизация 146", "cost": 2.0e9,   "desc": "Весь пассивный доход +25%" }
]

const UP_THRESHOLDS: Array[int] = [1, 10, 25, 50, 100, 150]
const UP_TIERS: Array[String] = ["Грубая настройка", "Заточка", "Оптимизация", "Мутация", "Усиление", "Вознесение"]

const CLICK_CAP: int = 5
const CRIT_BASE: float = 5.0
const GROWTH_FLOOR: float = 1.08
const OVERDRIVE_START: int = 100
const OVERDRIVE_STEP: int = 25
const OVERDRIVE_MULT: float = 2.5
const ARCH_SYNERGY_PER_BLD: float = 0.015

const SHARD_DIV: float = 1.5e6
const SHARD_BONUS: float = 0.02
const MIN_NEW_SHARDS: int = 5

const BUFF_MULT: float = 7.0
const BUFF_SEC: float = 15.0
const GLITCH_LIFE: float = 8.0
const GLITCH_LOSS: float = 0.05
const PURIFY_FRAC: float = 0.5
const OFFLINE_RATE: float = 0.5
const OFFLINE_CAP_H: float = 8.0
const SYNC_MULT: float = 1.25

const PERK_KEYS: Array[String] = [
	"inc_add", "click_mult", "click_flat", "click_pct_add", "click_cap_add",
	"crit_chance", "crit_mult_add", "growth_red", "offline_add", "offline_cap_add",
	"cost_red", "up_cost_red", "up_bonus", "per_bld_100", "diversity",
	"glitch_life_add", "glitch_loss_red", "glitch_buff_add", "glitch_buff_mult_add",
	"glitch_freq", "glitch_grab", "fake_gain", "fake_freq",
	"shard_bonus_add", "shard_gain", "min_shard_red", "curse_red", "reward_mult",
	"deal_interval_red", "rush_dur", "rush_mult", "start_coins", "start_piggy", "per_reinc"
]

const TIER_COUNTS: Array[int] = [1, 3, 5, 5, 5, 5, 5, 3, 2, 1]
const TIER_COST: Array[int] = [1, 2, 3, 5, 8, 12, 18, 27, 40, 60]

const TREE_BRANCHES: Array[Dictionary] = [
	{
		"key": "b", "name": "Ветвь Крови", "label": "КРОВЬ", "ang": 180.0, "col": "#ff1e38",
		"bridge": { "id": "brB", "name": "Мост Крови", "e": { "click_mult": 0.1 } },
		"nodes": [
			["Первая кровь", { "click_flat": 1.0 }],
			["Заточенные когти", { "click_mult": 0.05 }], ["Метка охотника", { "crit_chance": 0.01 }], ["Жажда", { "click_pct_add": 0.002 }],
			["Рваные раны", { "click_mult": 0.06 }], ["Кровавая искра", { "crit_chance": 0.015 }], ["Привкус железа", { "click_flat": 3.0 }], ["Горячая кровь", { "click_pct_add": 0.003 }], ["Быстрые лапы", { "click_cap_add": 1 }],
			["Глубокий укус", { "crit_mult_add": 1.0 }], ["Алая вспышка", { "click_mult": 0.08 }], ["Пульс 146", { "click_pct_add": 0.004 }], ["Охотничий азарт", { "crit_chance": 0.02 }], ["Мясной крюк", { "click_flat": 8.0 }],
			["Ритм бойни", { "click_cap_add": 1 }], ["Кровавый поток", { "click_mult": 0.1 }], ["Хруст костей", { "crit_mult_add": 2.0 }], ["Резня", { "click_pct_add": 0.005 }], ["Прицельный удар", { "crit_chance": 0.025 }],
			["Багровый рефлекс", { "click_cap_add": 2 }], ["Ярость Лиса", { "click_mult": 0.12 }], ["Вены как провода", { "click_pct_add": 0.006 }], ["Хищный глаз", { "crit_chance": 0.03 }], ["Острее бритвы", { "click_flat": 25.0 }],
			["Перелом", { "crit_mult_add": 3.0 }], ["Багровая жатва", { "click_mult": 0.15 }], ["Кинетический укус", { "click_pct_add": 0.008 }], ["Метроном смерти", { "click_cap_add": 2 }], ["Аортный разрыв", { "crit_chance": 0.035 }],
			["Ураган когтей", { "click_mult": 0.2, "click_cap_add": 1 }], ["Кровавая алгебра", { "click_pct_add": 0.012 }], ["Бойня без остановки", { "crit_mult_add": 4.0, "crit_chance": 0.02 }],
			["Сердцебиение Бога", { "click_pct_add": 0.015, "click_mult": 0.25 }], ["Палач 146", { "crit_chance": 0.05, "crit_mult_add": 6.0 }],
			["КРОВАВЫЙ ЛИС", { "click_mult": 0.5, "click_pct_add": 0.02, "click_flat": 100.0 }]
		]
	},
	{
		"key": "d", "name": "Ветвь Данных", "label": "ДАННЫЕ", "ang": 0.0, "col": "#00e5ff",
		"bridge": { "id": "brD", "name": "Мост Данных", "e": { "cost_red": 0.03 } },
		"nodes": [
			["Чистый лист", { "cost_red": 0.02 }],
			["Дешёвая рабсила", { "cost_red": 0.02 }], ["Кэш-память", { "offline_add": 0.05 }], ["Алгоритм роста", { "growth_red": 0.001 }],
			["Оптовые закупки", { "cost_red": 0.03 }], ["Ночной режим", { "offline_cap_add": 2.0 }], ["Рефакторинг", { "growth_red": 0.0015 }], ["Скидка для своих", { "up_cost_red": 0.05 }], ["Связка модулей", { "diversity": 0.004 }],
			["Дефрагментация", { "inc_add": 0.03 }], ["Сжатие цен", { "growth_red": 0.002 }], ["Фоновые процессы", { "offline_add": 0.08 }], ["Конвейер", { "per_bld_100": 0.01 }], ["Бракованные чертежи", { "up_cost_red": 0.06 }],
			["Резервный канал", { "offline_cap_add": 3.0 }], ["Теневой бюджет", { "cost_red": 0.04 }], ["Синергия блоков", { "diversity": 0.006 }], ["Мемоизация", { "growth_red": 0.0025 }], ["Паразитный доход", { "inc_add": 0.04 }],
			["Автопилот", { "offline_add": 0.1 }], ["Распределённый кэш", { "per_bld_100": 0.015 }], ["Контрабандные поставки", { "cost_red": 0.05 }], ["Ускорение улучшений", { "up_bonus": 0.03 }], ["Параллельность", { "inc_add": 0.05 }],
			["Нулевая задержка", { "growth_red": 0.003 }], ["Серверная ферма", { "per_bld_100": 0.02 }], ["Спящий режим", { "offline_cap_add": 4.0 }], ["Многоуровневая синергия", { "diversity": 0.008 }], ["Оптимизатор 146", { "up_cost_red": 0.08 }],
			["Квантовый кэш", { "offline_add": 0.15, "offline_cap_add": 4.0 }], ["Бесконечный цикл", { "growth_red": 0.004, "cost_red": 0.05 }], ["Теневая сеть", { "inc_add": 0.08, "up_bonus": 0.05 }],
			["Архив мёртвых душ", { "per_bld_100": 0.03, "diversity": 0.01 }], ["Безлимитный трафик", { "growth_red": 0.005, "up_bonus": 0.08 }],
			["ЗОЛОТОЕ СЕЧЕНИЕ", { "growth_red": 0.008, "inc_add": 0.15, "offline_add": 0.2 }]
		]
	},
	{
		"key": "g", "name": "Ветвь Глитча", "label": "ГЛИТЧ", "ang": 270.0, "col": "#d6ff3a",
		"bridge": { "id": "brG", "name": "Мост Глитча", "e": { "glitch_life_add": 1.0 } },
		"nodes": [
			["Битый пиксель", { "glitch_life_add": 1.0 }],
			["Эхо сбоя", { "glitch_freq": 0.05 }], ["Мягкий откат", { "glitch_loss_red": 0.1 }], ["Эхо-ячейка", { "glitch_grab": 2.0 }],
			["Долгий отклик", { "glitch_life_add": 1.0 }], ["Жадный перехват", { "glitch_grab": 5.0 }], ["Сброс шума", { "glitch_loss_red": 0.1 }], ["Ложный след", { "fake_gain": 3.0 }], ["Шум в канале", { "glitch_freq": 0.06 }],
			["Буферный разгон", { "glitch_buff_add": 3.0 }], ["Синхронный сбой", { "inc_add": 0.02 }], ["Фальшивая дверь", { "fake_freq": 0.1 }], ["Страховка сбоя", { "glitch_loss_red": 0.15 }], ["Глитч-резерв", { "glitch_grab": 6.0 }],
			["Перегрузка", { "glitch_buff_mult_add": 1.0 }], ["Чужие деньги", { "fake_gain": 5.0 }], ["Ускоренный сбой", { "glitch_freq": 0.06 }], ["Резонанс", { "inc_add": 0.03 }], ["Дрожащая рука", { "glitch_life_add": 1.5 }],
			["Кража кадров", { "glitch_grab": 10.0 }], ["Очистка буфера", { "glitch_buff_add": 3.0 }], ["Ловушка для лжи", { "fake_freq": 0.15 }], ["Гнилой компилятор", { "glitch_freq": 0.07 }], ["Питательный сбой", { "glitch_grab": 8.0 }],
			["Растяжка буфера", { "glitch_buff_add": 5.0 }], ["Выгодный обман", { "fake_gain": 8.0 }], ["Всплеск данных", { "inc_add": 0.04 }], ["Безболезненный сбой", { "glitch_loss_red": 0.2 }], ["Генератор ошибок", { "glitch_buff_mult_add": 1.5 }],
			["Каскад ERROR", { "glitch_grab": 20.0, "glitch_freq": 0.08 }], ["Глитч-поток", { "glitch_buff_add": 4.0, "glitch_freq": 0.05 }], ["Мастер подлога", { "fake_gain": 12.0, "fake_freq": 0.2 }],
			["Хаос-двигатель", { "inc_add": 0.06, "glitch_buff_mult_add": 2.0 }], ["Режим бога ошибок", { "glitch_loss_red": 0.3, "glitch_life_add": 2.0 }],
			["ТОЧКА СИНГУЛЯРНОГО СБОЯ", { "inc_add": 0.12, "glitch_grab": 30.0, "glitch_buff_mult_add": 2.5, "glitch_freq": 0.1 }]
		]
	},
	{
		"key": "c", "name": "Ветвь Культа", "label": "КУЛЬТ", "ang": 90.0, "col": "#c77dff",
		"bridge": { "id": "brC", "name": "Мост Культа", "e": { "shard_bonus_add": 0.002 } },
		"nodes": [
			["Первая молитва", { "shard_bonus_add": 0.002 }],
			["Алтарная свеча", { "start_coins": 500.0 }], ["Шёпот паствы", { "per_reinc": 0.01 }], ["Кровавый шрам", { "curse_red": 0.05 }],
			["Пепел предков", { "shard_gain": 0.03 }], ["Дар первых", { "start_piggy": 5.0 }], ["Скорбь", { "rush_dur": 30.0 }], ["Покаяние", { "curse_red": 0.06 }], ["Тайный псалом", { "shard_bonus_add": 0.002 }],
			["Культ чистого тела", { "per_reinc": 0.015 }], ["Ритуал спешки", { "rush_mult": 0.25 }], ["Щедрый дьявол", { "reward_mult": 0.05 }], ["Урожай душ", { "shard_gain": 0.04 }], ["Пепельный капитал", { "start_coins": 5000.0 }],
			["Отпущение", { "curse_red": 0.08 }], ["Хор мёртвых", { "shard_bonus_add": 0.003 }], ["Рожденные заново", { "start_piggy": 10.0 }], ["Ускорение рассвета", { "rush_dur": 45.0 }], ["Договорная сила", { "deal_interval_red": 0.05 }],
			["Слепая вера", { "per_reinc": 0.02 }], ["Золото алтаря", { "start_coins": 50000.0 }], ["Оптовая жертва", { "reward_mult": 0.08 }], ["Колесо жатвы", { "shard_gain": 0.05 }], ["Милость Лиса", { "min_shard_red": 1.0 }],
			["Вечный прах", { "shard_bonus_add": 0.004 }], ["Время течёт вспять", { "rush_mult": 0.4 }], ["Грех без цены", { "curse_red": 0.1 }], ["Фанатизм", { "per_reinc": 0.025 }], ["Конвейер душ", { "shard_gain": 0.06 }],
			["Купель мучений", { "reward_mult": 0.1, "deal_interval_red": 0.05 }], ["Лисий псалтырь", { "start_coins": 1.0e6, "start_piggy": 20.0 }], ["Мессия руин", { "rush_dur": 90.0, "rush_mult": 0.35 }],
			["Отречение от боли", { "curse_red": 0.15, "min_shard_red": 1.0 }], ["Алтарь вечной ночи", { "shard_bonus_add": 0.006, "shard_gain": 0.08 }],
			["ВЕРХОВНЫЙ ЖРЕЦ 146", { "per_reinc": 0.04, "shard_bonus_add": 0.01, "reward_mult": 0.15, "rush_mult": 0.5, "curse_red": 0.1 }]
		]
	}
]
