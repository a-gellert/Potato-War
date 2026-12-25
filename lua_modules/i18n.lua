-- lua_modules/i18n.lua
-- Internationalization module for Potato War (EN, RU, PT, FR, ES, TR)
-- Auto-detects language from Poki SDK, browser (html5), or system settings.

local M = {}

M.LANG_RU = "ru"
M.LANG_EN = "en"
M.LANG_PT = "pt"
M.LANG_FR = "fr"
M.LANG_ES = "es"
M.LANG_TR = "tr"

-- Supported languages in the order used by the language button
M.LANGS = { "en", "ru", "pt", "fr", "es", "tr" }

local supported = {}
for _, code in ipairs(M.LANGS) do supported[code] = true end

M.current_lang = M.LANG_EN

local dictionary = {
	ru = {
		-- Main Menu
		title = "GREAT POTATO WAR",
		subtitle = "Битва Картошек — Пошаговая артиллерия",
		btn_campaign = "БОЙ",
		btn_battle = "БОЙ",
		btn_upgrades = "ПРОКАЧКА / УЛУЧШЕНИЯ",
		btn_quick_bot = "БЫСТРЫЙ БОЙ VS БОТ",
		upgrades_title = "ГЛОБАЛЬНЫЕ УЛУЧШЕНИЯ",

		-- Campaign Map
		camp_title = "КАРТА ВОЙНЫ",
		camp_sectors_fmt = "Секторы: %d/%d (%d%%)",
		camp_supplies_fmt = "Припасы: %d",
		camp_turn_fmt = "Ход: %d",
		camp_recon_dossier = "ДОСЬЕ РАЗВЕДКИ",
		camp_owner_blue = "Контроль: СИНИЕ",
		camp_owner_red = "Контроль: КРАСНЫЕ",
		camp_def_fmt = "Оборона: %s (%s)",
		camp_def_1 = "Полевой лагерь",
		camp_def_2 = "Укрепленный форпост",
		camp_def_3 = "Бункерная цитадель",
		camp_garrison_fmt = "Гарнизон: %d картошки",
		camp_income_fmt = "Доход: +%d / ход",
		camp_terrain_fmt = "Рельеф: %s",
		camp_status_ready = "Рубеж готов к штурму",
		camp_status_deep = "В тылу врага (нет границы)",
		camp_status_under_attack = "ВРАГ АТАКУЕТ СЕКТОР!",
		camp_status_defend = "Союзный рубеж обороны",
		camp_btn_attack = "В АТАКУ!",
		camp_btn_fortify = "УКРЕПИТЬ (%d )",
		camp_btn_max_fort = "МАКС. УКРЕПЛЕНИЕ",
		camp_btn_back = "В МЕНЮ",
		camp_hint_bottom = "Кликните на сектор для разведданных. Золотая линия — линия фронта.",
		camp_alert_siren = "ТРЕВОГА! ВРАЖЕСКИЙ ШТУРМ СЕКТОРА #%02d!",

		-- Lobby
		lobby_title = "НАСТРОЙКА БОЯ",
		lobby_subtitle = "Настройте параметры командной битвы",
		lbl_potatoes_count = "Картошек в команде:",
		lbl_mode = "Соперник:",
		mode_bot_opt = "Против Бота",
		mode_human_opt = "Против Человека",
		lbl_skin_blue = "Шапка Синих:",
		lbl_skin_red = "Шапка Красных:",
		lbl_location = "Местность:",
		lbl_relief = "Рельеф:",
		btn_start_battle = "В БОЙ!",
		btn_back = "НАЗАД",
		btn_buy = "КУПИТЬ (%d)",
		btn_max = "МАКСИМУМ",
		level_format = "Ур. %d/%d",
		hint_controls = "Управление: A / D — ходьба | W / Пробел — прыжок | Q / клик слева — арсенал\nСтрельба: зажмите мышь/экран, направьте прицел на врага и отпустите!",
		lang_btn = "ЯЗЫК: RU",

		-- HUD
		turn_blue = "Ход: Картошка (Синие)",
		turn_red_bot = "Ход: Компьютер (Красные)",
		turn_red_pvp = "Ход: Игрок 2 (Красные)",
		turn_red_pvp_bot = "Ход: PvP Бот (Красные)",
		weapon_grenade = "ГОРЯЧАЯ КАРТОШКА",
		weapon_rifle = "ШАМПУР-СНАЙПЕР",
		weapon_knife = "КАРТОФЕЛЕЧИСТКА",
		weapon_molotov = "ФРИТЮРНОЕ МАСЛО",
		weapon_burst = "ФРИ-АВТОМАТ",
		weapon_bazooka = "ПЮРЕ-БАЗУКА",
		weapon_shotgun = "КУХОННАЯ ТЁРКА",
		weapon_holy_grenade = "ЗОЛОТОЙ КЛУБЕНЬ",
		weapon_beetle = "КОЛОРАДСКИЙ ДЕСАНТ",
		weapon_drill = "ГРЯДКОВЫЙ БУР",
		weapon_pepper = "ПЕРЦЕМОЛКА «ЧИЛИ»",
		weapon_garlic = "ЧЕСНОЧНЫЙ ДИНАМИТ",
		touch_left = "",
		touch_jump = "",
		touch_right = "",
		btn_pause = "МЕНЮ",
		btn_inventory = "ОРУЖИЕ",
		inventory_title = "АРСЕНАЛ ОРУЖИЯ",
		inventory_sub = "ВЫБЕРИТЕ ОРУЖИЕ ДЛЯ ВЫСТРЕЛА",
		ftue_status_concussed_title = "💫 ОГЛУШЕНИЕ",
		ftue_status_concussed_desc = "Сбивает прицел, отнимает время хода и замедляет бойца!",
		ftue_status_burning_title = "🔥 ОЖОГ",
		ftue_status_burning_desc = "Наносит 14 урона каждый ход и поджигает траву вокруг!",
		ftue_status_poisoned_title = "🧪 ТОКСИН",
		ftue_status_poisoned_desc = "Наносит 10 урона каждый ход, разъедая сквозь защиту!",
		ftue_status_glued_title = "🍯 ЗАЛИПАНИЕ",
		ftue_status_glued_desc = "Приклеивает к земле: запрещает прыжки и тормозит ход!",
		points_lbl = "Очки: ",
		mission_format = "Арена %d",
		mode_bot = "Бой vs Бот",
		mode_pvp = "Игра 1 на 1",
		mode_pvp_bots = "PvP 3x3 vs Боты",
		tutorial_hint = "Направь прицел на врага и отпусти для выстрела!",
		tutorial_sub = "Зажми экран/мышь и потяни в сторону врага",
		cards_start_title = "ВЫБЕРИТЕ БОНУС АРЕНЫ",
		cards_start_subtitle = "Выберите оружие или усиление на эту арену",

		-- Game Over
		victory = "ПОБЕДА!",
		defeat = "ПОРАЖЕНИЕ!",
		draw = "НИЧЬЯ!",
		sub_victory = "Синяя команда картошек разгромила соперника!",
		sub_defeat = "Красные картошки одержали победу!",
		sub_draw = "Все картошки превратились в пюре!",
		btn_rematch = "НАЧАТЬ ЗАНОВО",
		btn_play_again = "СЫГРАТЬ ЕЩЕ РАЗ",
		btn_next_level = "СЛЕДУЮЩАЯ АРЕНА",
		btn_revive = "ВОСКРЕСИТЬСЯ (+50 HP)",
		btn_shop = "МАГАЗИН ШАПОК",
		btn_menu = "ГЛАВНОЕ МЕНЮ",
		achieve_bonus = "БОНУСЫ ЗА МАСТЕРСТВО:",
		achieve_total = "ИТОГО:",
		air_raid_warn = "ВОЗДУШНЫЙ НАЛЕТ!",
		debrief_title = "ВОЕННАЯ СВОДКА ГЕНШТАБА",
		debrief_sector_liberated = "СЕКТОР %s ОСВОБОЖДЕН!",
		debrief_sub_liberated = "Флаг Синих поднят! Сектор перешел под контроль штаба.",
		debrief_attack_repelled = "АТАКА ОТБИТА: %s!",
		debrief_sub_repelled = "Вражеский штурм сокрушен! Оборона рубежа удержана.",
		debrief_sector_lost = "СЕКТОР %s ПОТЕРЯН!",
		debrief_sub_lost = "Оборона прорвана Красными. Сектор перешел к врагу.",
		debrief_assault_failed = "ШТУРМ ЗАХЛЕБНУЛСЯ",
		debrief_sub_failed = "Штурмовой отряд понес потери и отступил на базу.",
		debrief_campaign_won = "ОСТРОВ ПОЛНОСТЬЮ ОСВОБОЖДЕН!",
		debrief_sub_camp_won = "Все 18 секторов под контролем Синих! Кампания выиграна!",
		debrief_campaign_lost = "КАМПАНИЯ ПРОИГРАНА",
		debrief_sub_camp_lost = "Все опорные пункты пали. Штаб эвакуирован.",
		btn_return_hq = "ВЕРНУТЬСЯ В ШТАБ",
		frontline_minimap = "КАРТА ЛИНИИ ФРОНТА",
		frontline_control_fmt = "Контроль острова: %d / 18 (%d%%)",
		debrief_combat_report = "БОЕВОЕ ДОНЕСЕНИЕ",

		-- GUI extras
		wind_title = "ВЕТЕР:",
		wind_unit = " м/с",
		name_you = "ТЫ",
		name_enemy = "ВРАГ",
		toast_pts_fmt = " +%d очков!",
		tut_tap_sling = "ОТТЯНИ НАЗАД от врага и отпусти для выстрела!",
		tut_tap_direct = "ЗАЖМИ и ПОТЯНИ в сторону врага для выстрела!",
		tut_arena_sling = "Оттяни назад и отпусти для выстрела!",
		barracks_title = "КАЗАРМА И ПРОКАЧКА БАНДЫ",
		barracks_stars = "Звезды: ",
		barracks_buy_star = "+1 звезда за 1000 очков",
		barracks_spud = "Боец #",
		barracks_stats_fmt = "HP: %d | Скор: %d%%",
		barracks_max = "МАКС. КЛАСС\nБоец обучен",
		barracks_promote_fmt = "%s (%d зв.)",
		barracks_slot_locked = "Слот заблокирован",
		barracks_unlock_fmt = "Открыть бойца\n(%d %s)",
		barracks_unlock_first = "Сначала откройте\nбойца #3",
		star_one = "звезда",
		stars_few = "звезды",
		stars_many = "звезд",
		camp_btn_barracks = "КАЗАРМА",
		ter_hills = "Холмы",
		ter_flat = "Равнина",
		ter_canyon_bridge = "Каньон и Мост",
		ter_swiss_cheese = "Сырный Каньон",
		ter_floating_islands = "Парящие Острова",
		ter_cavern = "Пещеры",
		ter_bunkers = "Бункеры",
		ter_islands = "Острова",
		ter_pyramid_temple = "Пирамиды",
		ter_twin_peaks = "Двойные Вершины",
		ter_valley_caves = "Долина Пещер",
		ter_crater_field = "Поле Воронок",
		ter_mushroom_grove = "Грибная Роща",
		insp_defense = "Оборона: ",
		insp_repel = "ОТБИТЬ АТАКУ!",
		insp_enemy_base = "ВРАЖЕСКАЯ БАЗА",
		go_ready_title = "ТЫ ГОТОВ К БОЮ!",
		go_ready_sub = "Тренировка завершена на отлично. Враг повержен!",
		go_start_campaign = "НАЧАТЬ КАМПАНИЮ",
		go_retry = "ПОВТОРИТЬ",
		go_legend_fmt = "СИНИЕ: %d КРАСНЫЕ: %d",
		go_win_detail_fmt = "Сектор: %s • Гарнизон противника разбит",
		go_win_front_fmt = "Укрепления рубежа: %s • Доход базы: +%s/ход",
		go_lose_detail_fmt = "Сектор: %s • Наш отряд понес потери",
		go_lose_front_fmt = "Статус рубежа: %s • Под контролем противника",
		go_detail_default = "Бой завершен. Результаты занесены в архив.",
		go_front_default = "Готовность к следующему раунду 100%",
		go_points_word = " ОЧКОВ",
		go_no_casualties = " (+1 без потерь!)",
		go_bonus_fmt = " (Бонус +%s)",
		go_tip_keep = "Совет: Сохраните всех бойцов отряда для бонуса +1 звезда!",
		go_enemy_stronger = "Враг оказался сильнее. Перегруппируйтесь!",
		go_coins_word = "МОНЕТ",
		go_new_hat = "НОВАЯ ШАПКА РАЗБЛОКИРОВАНА!",
		go_default_hat = "КЕПКА БОЙЦА",
		go_hat_avail_fmt = "Доступна шапка «%s» (%s очков)! Нажмите «МАГАЗИН»",
		go_hat_progress_fmt = "%s / %s до шапки «%s» (Осталось %s очков)",
		menu_campaign = "КАРТА ВОЙНЫ (КАМПАНИЯ)",
		menu_quick = "БЫСТРЫЙ БОЙ",
		menu_shop = "МАГАЗИН ШАПОК",
		menu_back = "НАЗАД В МЕНЮ",
		shop_points_lbl = "Ваши очки: ",
		shop_equipped = "НАДЕТО",
		shop_equip = "НАДЕТЬ",
		shop_locked_fmt = "ЗАКРЫТО (%d)",
		-- Campaign+
		camp_plus_title_fmt = "КАМПАНИЯ+ %d",
		camp_plus_start_fmt = "НАЧАТЬ КАМПАНИЮ+ %d",
		camp_plus_reward_fmt = "Награда за победу: монеты +%s, звёзды +%d",
		camp_plus_hint = "Враги станут сильнее, а награды щедрее",
		-- Quick battle and daily challenge
		quick_custom = "Своя игра",
		quick_diff_fmt = "Сложность: %s, %dx%d",
		quick_diff_easy = "лёгкая",
		quick_diff_normal = "обычная",
		quick_diff_hard = "высокая",
		daily_title = "Вызов дня",
		daily_card_reward = "Награда: +%d и стальной ящик",
		daily_card_streak = "Серия побед: %d. Не прерывай!",
		daily_card_won = "Победа есть! Серия: %d",
		daily_result_bonus = "Награда дня получена! Серия побед: %d",
		daily_result_claimed = "Награда за сегодня уже получена",
		daily_result_retry = "Победите, чтобы получить награду дня",
		daily_mod_storm = "Буря",
		daily_mod_storm_desc = "Сильный ветер каждый ход",
		daily_mod_grenades = "Только гранаты",
		daily_mod_grenades_desc = "Всё прочее оружие убрано",
		daily_mod_half_hp = "Половина HP",
		daily_mod_half_hp_desc = "У всех вдвое меньше здоровья",
		daily_mod_double_damage = "Двойной урон",
		daily_mod_double_damage_desc = "Снаряды бьют вдвое сильнее",
		daily_mod_crates = "Дождь ящиков",
		daily_mod_crates_desc = "Припасы падают постоянно",
		daily_mod_big_blasts = "Большие взрывы",
		daily_mod_big_blasts_desc = "Воронки в полтора раза шире",
		skill_card_title_fmt = "Навык: %s",
		skill_hint_touch = "Нажмите до выстрела. Ход не тратится.",
		skill_hint_key = "Клавиша E или кнопка, до выстрела. Ход не тратится.",
		skill_useless = "Лечить некого",
		skill_squad_fmt = "Навык: %s (перезарядка %d)",
		-- battle HUD
		hud_turn_blue = "ХОД СИНИХ",
		hud_turn_red = "ХОД КРАСНЫХ",
		hud_team_blue = "СИНИЕ",
		hud_team_red = "КРАСНЫЕ",
		hud_no_dash = "Вода! Без рывка",
		hud_leap_up = "Вода! Прыжок вверх",
	},
	en = {
		-- Main Menu
		title = "GREAT POTATO WAR",
		subtitle = "Potato Battle — Turn-Based Artillery",
		btn_campaign = "BATTLE",
		btn_battle = "BATTLE",
		btn_upgrades = "UPGRADES & PERKS",
		btn_quick_bot = "QUICK BATTLE VS BOT",
		upgrades_title = "META UPGRADES",

		-- Campaign Map
		camp_title = "WAR MAP",
		camp_sectors_fmt = "Sectors: %d/%d (%d%%)",
		camp_supplies_fmt = "Supplies: %d",
		camp_turn_fmt = "Turn: %d",
		camp_recon_dossier = "RECON DOSSIER",
		camp_owner_blue = "Control: BLUE",
		camp_owner_red = "Control: RED",
		camp_def_fmt = "Defense: %s (%s)",
		camp_def_1 = "Field Camp",
		camp_def_2 = "Fortified Outpost",
		camp_def_3 = "Bunker Citadel",
		camp_garrison_fmt = "Garrison: %d potatoes",
		camp_income_fmt = "Income: +%d / turn",
		camp_terrain_fmt = "Relief: %s",
		camp_status_ready = "Frontline ready to assault",
		camp_status_deep = "Deep in enemy territory",
		camp_status_under_attack = "ENEMY ATTACKING SECTOR!",
		camp_status_defend = "Allied defensive line",
		camp_btn_attack = "ATTACK!",
		camp_btn_fortify = "FORTIFY (%d )",
		camp_btn_max_fort = "MAX DEFENSE",
		camp_btn_back = "MENU",
		camp_hint_bottom = "Click a sector to view recon intel. Golden line is the active front line.",
		camp_alert_siren = "ALERT! ENEMY ASSAULT ON SECTOR #%02d!",

		-- Lobby
		lobby_title = "BATTLE LOBBY",
		lobby_subtitle = "Configure your team battle match",
		lbl_potatoes_count = "Potatoes per team:",
		lbl_mode = "Opponent:",
		mode_bot_opt = "vs Bot",
		mode_human_opt = "vs Human",
		lbl_skin_blue = "Blue Team Hat:",
		lbl_skin_red = "Red Team Hat:",
		lbl_location = "Location:",
		lbl_relief = "Relief:",
		btn_start_battle = "TO BATTLE!",
		btn_back = "BACK",
		btn_buy = "BUY (%d)",
		btn_max = "MAX LEVEL",
		level_format = "Lvl %d/%d",
		hint_controls = "Controls: A / D — Walk | W / Space — Jump | Q / left button — Arsenal\nShooting: Hold mouse/touch, drag towards enemy & release to fire!",
		lang_btn = "LANG: EN",

		-- HUD
		turn_blue = "Turn: Potatoes (Blue)",
		turn_red_bot = "Turn: Computer (Red)",
		turn_red_pvp = "Turn: Player 2 (Red)",
		turn_red_pvp_bot = "Turn: PvP Bot (Red)",
		weapon_grenade = "HOT POTATO",
		weapon_rifle = "SKEWER SNIPER",
		weapon_knife = "POTATO PEELER",
		weapon_molotov = "FRYING OIL",
		weapon_burst = "FRY-O-MATIC",
		weapon_bazooka = "MASH-ZOOKA",
		weapon_shotgun = "KITCHEN GRATER",
		weapon_holy_grenade = "HOLY SPUD",
		weapon_beetle = "BEETLE SWARM",
		weapon_drill = "GARDEN DRILL",
		weapon_pepper = "CHILI PEPPER MILL",
		weapon_garlic = "GARLIC DYNAMITE",
		touch_left = "",
		touch_jump = "",
		touch_right = "",
		btn_pause = "MENU",
		btn_inventory = "WEAPONS",
		inventory_title = "WEAPON ARSENAL",
		inventory_sub = "CHOOSE A WEAPON TO FIRE",
		ftue_status_concussed_title = "💫 STUNNED",
		ftue_status_concussed_desc = "Wobbles aim, cuts turn time, and cripples movement!",
		ftue_status_burning_title = "🔥 BURNING",
		ftue_status_burning_desc = "Deals 14 damage each turn and can ignite terrain!",
		ftue_status_poisoned_title = "🧪 POISON",
		ftue_status_poisoned_desc = "Deals 10 damage each turn, eating through defenses!",
		ftue_status_glued_title = "🍯 GLUED",
		ftue_status_glued_desc = "Traps the target on the ground: disables jumping and slows!",
		points_lbl = "Points: ",
		mission_format = "Arena %d",
		mode_bot = "Vs Bot Battle",
		mode_pvp = "1 vs 1 Game",
		mode_pvp_bots = "PvP 3v3 vs Bots",
		tutorial_hint = "Drag towards the enemy to aim, release to shoot!",
		tutorial_sub = "Hold touch / mouse and drag towards the target",
		cards_start_title = "CHOOSE ARENA BONUS",
		cards_start_subtitle = "Select weapon or supply bonus for this battle",

		-- Game Over
		victory = "VICTORY!",
		defeat = "DEFEAT!",
		draw = "DRAW!",
		sub_victory = "Blue potato team crushed the enemy!",
		sub_defeat = "Red potatoes won the battle!",
		sub_draw = "All potatoes turned into mashed potatoes!",
		btn_rematch = "RETRY FROM START",
		btn_play_again = "PLAY AGAIN",
		btn_next_level = "NEXT ARENA",
		btn_revive = "REVIVE (+50 HP)",
		btn_shop = "HAT SHOP",
		btn_menu = "MAIN MENU",
		achieve_bonus = "SKILL BONUSES:",
		achieve_total = "TOTAL:",
		air_raid_warn = "AIR RAID INCOMING!",
		debrief_title = "GENERAL STAFF COMBAT DEBRIEF",
		debrief_sector_liberated = "SECTOR %s LIBERATED!",
		debrief_sub_liberated = "Blue flag raised! Sector is under headquarters control.",
		debrief_attack_repelled = "ASSAULT REPELLED: %s!",
		debrief_sub_repelled = "Enemy assault crushed! Sector defense held.",
		debrief_sector_lost = "SECTOR %s LOST!",
		debrief_sub_lost = "Defense line breached by Red forces. Sector seized.",
		debrief_assault_failed = "ASSAULT FAILED",
		debrief_sub_failed = "Assault force took heavy casualties and retreated.",
		debrief_campaign_won = "ISLAND COMPLETELY LIBERATED!",
		debrief_sub_camp_won = "All 18 sectors under Blue Army control! Campaign won!",
		debrief_campaign_lost = "CAMPAIGN LOST",
		debrief_sub_camp_lost = "All strongholds fell. Headquarters evacuated.",
		btn_return_hq = "RETURN TO HQ",
		frontline_minimap = "FRONTLINE RADAR MAP",
		frontline_control_fmt = "Island Control: %d / 18 (%d%%)",
		debrief_combat_report = "COMBAT REPORT",

		-- GUI extras
		wind_title = "WIND:",
		wind_unit = " m/s",
		name_you = "YOU",
		name_enemy = "ENEMY",
		toast_pts_fmt = " +%d pts!",
		tut_tap_sling = "PULL BACK away from enemy and release to shoot!",
		tut_tap_direct = "HOLD & DRAG towards enemy to fire!",
		tut_arena_sling = "Pull back and release like a slingshot to shoot!",
		barracks_title = "BARRACKS & GANG PROMOTIONS",
		barracks_stars = "Stars: ",
		barracks_buy_star = "+1 star for 1000 pts",
		barracks_spud = "Spud #",
		barracks_stats_fmt = "HP: %d | Spd: %d%%",
		barracks_max = "MAX CLASS\nVeteran",
		barracks_promote_fmt = "%s (%d stars)",
		barracks_slot_locked = "Slot Locked",
		barracks_unlock_fmt = "Unlock Spud\n(%d %s)",
		barracks_unlock_first = "Unlock Spud #3\nfirst",
		star_one = "star",
		stars_few = "stars",
		stars_many = "stars",
		camp_btn_barracks = "BARRACKS",
		ter_hills = "Hills",
		ter_flat = "Plains",
		ter_canyon_bridge = "Canyon Bridge",
		ter_swiss_cheese = "Swiss Cheese",
		ter_floating_islands = "Floating Islands",
		ter_cavern = "Caverns",
		ter_bunkers = "Bunkers",
		ter_islands = "Islands",
		ter_pyramid_temple = "Pyramid Temple",
		ter_twin_peaks = "Twin Peaks",
		ter_valley_caves = "Valley Caves",
		ter_crater_field = "Crater Field",
		ter_mushroom_grove = "Mushroom Grove",
		insp_defense = "Defense: ",
		insp_repel = "REPEL ASSAULT!",
		insp_enemy_base = "ENEMY BASE",
		go_ready_title = "YOU ARE READY!",
		go_ready_sub = "Training completed with honors. Target eliminated!",
		go_start_campaign = "START CAMPAIGN",
		go_retry = "RETRY",
		go_legend_fmt = "BLUE: %d RED: %d",
		go_win_detail_fmt = "Sector: %s • Enemy garrison crushed",
		go_win_front_fmt = "Fortifications: %s • Base income: +%s/turn",
		go_lose_detail_fmt = "Sector: %s • Squad sustained casualties",
		go_lose_front_fmt = "Sector status: %s • Held by enemy",
		go_detail_default = "Combat finished. Records archived.",
		go_front_default = "Ready for next battle 100%",
		go_points_word = " POINTS",
		go_no_casualties = " (+1 no casualties!)",
		go_bonus_fmt = " (Bonus +%s)",
		go_tip_keep = "Tip: Keep all squad members alive for +1 star bonus!",
		go_enemy_stronger = "Enemy was stronger. Regroup your forces!",
		go_coins_word = "COINS",
		go_new_hat = "NEW HAT UNLOCKED!",
		go_default_hat = "FIGHTER CAP",
		go_hat_avail_fmt = "Hat '%s' available (%s pts)! Press 'SHOP'",
		go_hat_progress_fmt = "%s / %s to hat '%s' (%s pts to go)",
		menu_campaign = "WAR MAP (CAMPAIGN)",
		menu_quick = "QUICK BATTLE",
		menu_shop = "HAT SHOP",
		menu_back = "BACK TO MENU",
		shop_points_lbl = "Your points: ",
		shop_equipped = "EQUIPPED",
		shop_equip = "EQUIP",
		shop_locked_fmt = "LOCKED (%d)",
		-- Campaign+
		camp_plus_title_fmt = "CAMPAIGN+ %d",
		camp_plus_start_fmt = "START CAMPAIGN+ %d",
		camp_plus_reward_fmt = "Victory prize: coins +%s, stars +%d",
		camp_plus_hint = "Stronger enemies, richer rewards",
		-- Quick battle and daily challenge
		quick_custom = "Custom battle",
		quick_diff_fmt = "Difficulty: %s, %dv%d",
		quick_diff_easy = "easy",
		quick_diff_normal = "normal",
		quick_diff_hard = "hard",
		daily_title = "Daily challenge",
		daily_card_reward = "Reward: +%d and a steel crate",
		daily_card_streak = "Win streak: %d. Keep it up!",
		daily_card_won = "Won today! Streak: %d",
		daily_result_bonus = "Daily reward claimed! Win streak: %d",
		daily_result_claimed = "Today's reward is already claimed",
		daily_result_retry = "Win to claim today's reward",
		daily_mod_storm = "Gale",
		daily_mod_storm_desc = "Strong wind every turn",
		daily_mod_grenades = "Grenades only",
		daily_mod_grenades_desc = "No other weapons",
		daily_mod_half_hp = "Half HP",
		daily_mod_half_hp_desc = "Everyone has half the health",
		daily_mod_double_damage = "Double damage",
		daily_mod_double_damage_desc = "Shells hit twice as hard",
		daily_mod_crates = "Crate rain",
		daily_mod_crates_desc = "Airdrops keep falling",
		daily_mod_big_blasts = "Big blasts",
		daily_mod_big_blasts_desc = "Craters half again as wide",
		skill_card_title_fmt = "Skill: %s",
		skill_hint_touch = "Tap it before you shoot. Your turn goes on.",
		skill_hint_key = "Press E or the button before you shoot. Your turn goes on.",
		skill_useless = "No one to heal",
		skill_squad_fmt = "Skill: %s (recharge %d)",
		-- battle HUD
		hud_turn_blue = "BLUE'S TURN",
		hud_turn_red = "RED'S TURN",
		hud_team_blue = "BLUE",
		hud_team_red = "RED",
		hud_no_dash = "Water! No dash",
		hud_leap_up = "Water! Straight up",
	},
	pt = {
		-- Main Menu
		title = "GREAT POTATO WAR",
		subtitle = "Batalha de Batatas — Artilharia por Turnos",
		btn_campaign = "BATALHA",
		btn_battle = "BATALHA",
		btn_upgrades = "MELHORIAS E BÔNUS",
		btn_quick_bot = "BATALHA RÁPIDA VS BOT",
		upgrades_title = "MELHORIAS GLOBAIS",

		-- Campaign Map
		camp_title = "MAPA DE GUERRA",
		camp_sectors_fmt = "Setores: %d/%d (%d%%)",
		camp_supplies_fmt = "Suprimentos: %d",
		camp_turn_fmt = "Turno: %d",
		camp_recon_dossier = "DOSSIÊ DE RECONHECIMENTO",
		camp_owner_blue = "Controle: AZUIS",
		camp_owner_red = "Controle: VERMELHOS",
		camp_def_fmt = "Defesa: %s (%s)",
		camp_def_1 = "Acampamento de campo",
		camp_def_2 = "Posto fortificado",
		camp_def_3 = "Cidadela-bunker",
		camp_garrison_fmt = "Guarnição: %d batatas",
		camp_income_fmt = "Renda: +%d / turno",
		camp_terrain_fmt = "Relevo: %s",
		camp_status_ready = "Linha pronta para o assalto",
		camp_status_deep = "Em território inimigo (sem fronteira)",
		camp_status_under_attack = "O INIMIGO ATACA O SETOR!",
		camp_status_defend = "Linha de defesa aliada",
		camp_btn_attack = "ATACAR!",
		camp_btn_fortify = "FORTIFICAR (%d )",
		camp_btn_max_fort = "DEFESA MÁXIMA",
		camp_btn_back = "MENU",
		camp_hint_bottom = "Clique em um setor para ver o reconhecimento. A linha dourada é a linha de frente.",
		camp_alert_siren = "ALERTA! ASSALTO INIMIGO AO SETOR #%02d!",

		-- Lobby
		lobby_title = "CONFIGURAR BATALHA",
		lobby_subtitle = "Configure a partida por equipes",
		lbl_potatoes_count = "Batatas por equipe:",
		lbl_mode = "Oponente:",
		mode_bot_opt = "Contra Bot",
		mode_human_opt = "Contra Humano",
		lbl_skin_blue = "Chapéu dos Azuis:",
		lbl_skin_red = "Chapéu dos Vermelhos:",
		lbl_location = "Local:",
		lbl_relief = "Relevo:",
		btn_start_battle = "À BATALHA!",
		btn_back = "VOLTAR",
		btn_buy = "COMPRAR (%d)",
		btn_max = "MÁXIMO",
		level_format = "Nív. %d/%d",
		hint_controls = "Controles: A / D — andar | W / Espaço — pular | Q / botão esquerdo — arsenal\nTiro: segure o mouse/tela, mire no inimigo e solte!",
		lang_btn = "IDIOMA: PT",

		-- HUD
		turn_blue = "Turno: Batata (Azuis)",
		turn_red_bot = "Turno: Computador (Vermelhos)",
		turn_red_pvp = "Turno: Jogador 2 (Vermelhos)",
		turn_red_pvp_bot = "Turno: Bot PvP (Vermelhos)",
		weapon_grenade = "BATATA QUENTE",
		weapon_rifle = "ESPETO ATIRADOR",
		weapon_knife = "DESCASCADOR",
		weapon_molotov = "ÓLEO DE FRITURA",
		weapon_burst = "FRITA-MÁTICA",
		weapon_bazooka = "PURÊ-BAZUCA",
		weapon_shotgun = "RALADOR DE COZINHA",
		weapon_holy_grenade = "TUBÉRCULO DOURADO",
		weapon_beetle = "DESEMBARQUE DE BESOUROS",
		weapon_drill = "BROCA DE CANTEIRO",
		weapon_pepper = "MOEDOR DE PIMENTA CHILI",
		weapon_garlic = "DINAMITE DE ALHO",
		touch_left = "",
		touch_jump = "",
		touch_right = "",
		btn_pause = "MENU",
		btn_inventory = "ARMAS",
		inventory_title = "ARSENAL DE ARMAS",
		inventory_sub = "ESCOLHA UMA ARMA PARA ATIRAR",
		ftue_status_concussed_title = "💫 ATORDOAMENTO",
		ftue_status_concussed_desc = "Desvia a mira, reduz o tempo de turno e desacelera!",
		ftue_status_burning_title = "🔥 QUEIMADURA",
		ftue_status_burning_desc = "Causa 14 de dano por turno e incendeia o terreno!",
		ftue_status_poisoned_title = "🧪 VENENO",
		ftue_status_poisoned_desc = "Causa 10 de dano por turno, corroendo defesas!",
		ftue_status_glued_title = "🍯 GRUDADO",
		ftue_status_glued_desc = "Prende o alvo no chão: desativa pulos e desacelera!",
		points_lbl = "Pontos: ",
		mission_format = "Arena %d",
		mode_bot = "Batalha vs Bot",
		mode_pvp = "Jogo 1 contra 1",
		mode_pvp_bots = "PvP 3x3 vs Bots",
		tutorial_hint = "Mire no inimigo e solte para atirar!",
		tutorial_sub = "Segure o toque/mouse e arraste em direção ao inimigo",
		cards_start_title = "ESCOLHA O BÔNUS DA ARENA",
		cards_start_subtitle = "Escolha uma arma ou melhoria para esta arena",

		-- Game Over
		victory = "VITÓRIA!",
		defeat = "DERROTA!",
		draw = "EMPATE!",
		sub_victory = "A equipe azul de batatas esmagou o adversário!",
		sub_defeat = "As batatas vermelhas venceram!",
		sub_draw = "Todas as batatas viraram purê!",
		btn_rematch = "RECOMEÇAR",
		btn_play_again = "JOGAR NOVAMENTE",
		btn_next_level = "PRÓXIMA ARENA",
		btn_revive = "REVIVER (+50 HP)",
		btn_shop = "LOJA DE CHAPÉUS",
		btn_menu = "MENU PRINCIPAL",
		achieve_bonus = "BÔNUS DE MAESTRIA:",
		achieve_total = "TOTAL:",
		air_raid_warn = "ATAQUE AÉREO!",
		debrief_title = "RELATÓRIO DO ESTADO-MAIOR",
		debrief_sector_liberated = "SETOR %s LIBERTADO!",
		debrief_sub_liberated = "A bandeira azul foi hasteada! O setor está sob controle do quartel-general.",
		debrief_attack_repelled = "ATAQUE REPELIDO: %s!",
		debrief_sub_repelled = "O assalto inimigo foi esmagado! A defesa da linha resistiu.",
		debrief_sector_lost = "SETOR %s PERDIDO!",
		debrief_sub_lost = "Os Vermelhos romperam a defesa. O setor passou ao inimigo.",
		debrief_assault_failed = "ASSALTO FRACASSADO",
		debrief_sub_failed = "O esquadrão de assalto sofreu baixas e recuou para a base.",
		debrief_campaign_won = "ILHA TOTALMENTE LIBERTADA!",
		debrief_sub_camp_won = "Todos os 18 setores sob controle dos Azuis! Campanha vencida!",
		debrief_campaign_lost = "CAMPANHA PERDIDA",
		debrief_sub_camp_lost = "Todos os pontos fortes caíram. O quartel-general foi evacuado.",
		btn_return_hq = "VOLTAR AO QG",
		frontline_minimap = "MAPA DA LINHA DE FRENTE",
		frontline_control_fmt = "Controle da ilha: %d / 18 (%d%%)",
		debrief_combat_report = "RELATÓRIO DE COMBATE",

		-- GUI extras
		wind_title = "VENTO:",
		wind_unit = " m/s",
		name_you = "VOCÊ",
		name_enemy = "INIMIGO",
		toast_pts_fmt = " +%d pts!",
		tut_tap_sling = "PUXE PARA TRÁS, longe do inimigo, e solte para atirar!",
		tut_tap_direct = "SEGURE e ARRASTE em direção ao inimigo para atirar!",
		tut_arena_sling = "Puxe para trás e solte como um estilingue para atirar!",
		barracks_title = "QUARTEL E PROMOÇÕES DO BANDO",
		barracks_stars = "Estrelas: ",
		barracks_buy_star = "+1 estrela por 1000 pts",
		barracks_spud = "Batata #",
		barracks_stats_fmt = "HP: %d | Vel: %d%%",
		barracks_max = "CLASSE MÁX.\nVeterana",
		barracks_promote_fmt = "%s (%d estrelas)",
		barracks_slot_locked = "Vaga bloqueada",
		barracks_unlock_fmt = "Desbloquear batata\n(%d %s)",
		barracks_unlock_first = "Desbloqueie primeiro\na batata #3",
		star_one = "estrela",
		stars_few = "estrelas",
		stars_many = "estrelas",
		camp_btn_barracks = "QUARTEL",
		ter_hills = "Colinas",
		ter_flat = "Planície",
		ter_canyon_bridge = "Cânion e Ponte",
		ter_swiss_cheese = "Queijo Suíço",
		ter_floating_islands = "Ilhas Flutuantes",
		ter_cavern = "Cavernas",
		ter_bunkers = "Bunkers",
		ter_islands = "Ilhas",
		ter_pyramid_temple = "Templo Pirâmide",
		ter_twin_peaks = "Picos Gêmeos",
		ter_valley_caves = "Cavernas do Vale",
		ter_crater_field = "Campo de Crateras",
		ter_mushroom_grove = "Bosque de Cogumelos",
		insp_defense = "Defesa: ",
		insp_repel = "REPELIR ASSALTO!",
		insp_enemy_base = "BASE INIMIGA",
		go_ready_title = "VOCÊ ESTÁ PRONTO!",
		go_ready_sub = "Treinamento concluído com louvor. Alvo eliminado!",
		go_start_campaign = "INICIAR CAMPANHA",
		go_retry = "TENTAR DE NOVO",
		go_legend_fmt = "AZUIS: %d VERMELHOS: %d",
		go_win_detail_fmt = "Setor: %s • Guarnição inimiga esmagada",
		go_win_front_fmt = "Fortificações: %s • Renda da base: +%s/turno",
		go_lose_detail_fmt = "Setor: %s • Nosso esquadrão sofreu baixas",
		go_lose_front_fmt = "Status do setor: %s • Em poder do inimigo",
		go_detail_default = "Combate encerrado. Registros arquivados.",
		go_front_default = "Pronto para a próxima batalha 100%",
		go_points_word = " PONTOS",
		go_no_casualties = " (+1 sem baixas!)",
		go_bonus_fmt = " (Bônus +%s)",
		go_tip_keep = "Dica: mantenha todo o esquadrão vivo para ganhar +1 estrela!",
		go_enemy_stronger = "O inimigo era mais forte. Reagrupe suas forças!",
		go_coins_word = "MOEDAS",
		go_new_hat = "NOVO CHAPÉU DESBLOQUEADO!",
		go_default_hat = "BONÉ DO LUTADOR",
		go_hat_avail_fmt = "Chapéu '%s' disponível (%s pts)! Toque em 'LOJA'",
		go_hat_progress_fmt = "%s / %s para o chapéu '%s' (faltam %s pts)",
		menu_campaign = "MAPA DE GUERRA (CAMPANHA)",
		menu_quick = "BATALHA RÁPIDA",
		menu_shop = "LOJA DE CHAPÉUS",
		menu_back = "VOLTAR AO MENU",
		shop_points_lbl = "Seus pontos: ",
		shop_equipped = "EQUIPADO",
		shop_equip = "EQUIPAR",
		shop_locked_fmt = "BLOQUEADO (%d)",
		-- Campaign+
		camp_plus_title_fmt = "CAMPANHA+ %d",
		camp_plus_start_fmt = "COMEÇAR CAMPANHA+ %d",
		camp_plus_reward_fmt = "Prêmio da vitória: moedas +%s, estrelas +%d",
		camp_plus_hint = "Inimigos mais fortes, prêmios maiores",
		-- Quick battle and daily challenge
		quick_custom = "Personalizada",
		quick_diff_fmt = "Dificuldade: %s, %dx%d",
		quick_diff_easy = "fácil",
		quick_diff_normal = "normal",
		quick_diff_hard = "difícil",
		daily_title = "Desafio do dia",
		daily_card_reward = "Prêmio: +%d e caixa de aço",
		daily_card_streak = "Vitórias seguidas: %d. Continue!",
		daily_card_won = "Vencido! Sequência: %d",
		daily_result_bonus = "Prêmio do dia recebido! Sequência: %d",
		daily_result_claimed = "O prêmio de hoje já foi recebido",
		daily_result_retry = "Vença para ganhar o prêmio do dia",
		daily_mod_storm = "Vendaval",
		daily_mod_storm_desc = "Vento forte em todo turno",
		daily_mod_grenades = "Só granadas",
		daily_mod_grenades_desc = "Sem outras armas",
		daily_mod_half_hp = "Meia vida",
		daily_mod_half_hp_desc = "Todos com metade da vida",
		daily_mod_double_damage = "Dano em dobro",
		daily_mod_double_damage_desc = "Os disparos ferem o dobro",
		daily_mod_crates = "Chuva de caixas",
		daily_mod_crates_desc = "Caixas caem sem parar",
		daily_mod_big_blasts = "Explosões enormes",
		daily_mod_big_blasts_desc = "Crateras 50% mais largas",
		skill_card_title_fmt = "Habilidade: %s",
		skill_hint_touch = "Toque antes de atirar. O turno continua.",
		skill_hint_key = "Tecla E ou o botão antes de atirar. O turno continua.",
		skill_useless = "Ninguém para curar",
		skill_squad_fmt = "Habilidade: %s (recarga %d)",
		-- battle HUD
		hud_turn_blue = "VEZ DOS AZUIS",
		hud_turn_red = "VEZ DOS VERMELHOS",
		hud_team_blue = "AZUL",
		hud_team_red = "VERMELHO",
		hud_no_dash = "Água! Sem investida",
		hud_leap_up = "Água! Pulo para cima",
	},
	fr = {
		-- Main Menu
		title = "GREAT POTATO WAR",
		subtitle = "Bataille de Patates — Artillerie au tour par tour",
		btn_campaign = "COMBAT",
		btn_battle = "COMBAT",
		btn_upgrades = "AMÉLIORATIONS ET BONUS",
		btn_quick_bot = "COMBAT RAPIDE VS BOT",
		upgrades_title = "AMÉLIORATIONS GLOBALES",

		-- Campaign Map
		camp_title = "CARTE DE GUERRE",
		camp_sectors_fmt = "Secteurs : %d/%d (%d%%)",
		camp_supplies_fmt = "Provisions : %d",
		camp_turn_fmt = "Tour : %d",
		camp_recon_dossier = "DOSSIER DE RECONNAISSANCE",
		camp_owner_blue = "Contrôle : BLEUS",
		camp_owner_red = "Contrôle : ROUGES",
		camp_def_fmt = "Défense : %s (%s)",
		camp_def_1 = "Camp de campagne",
		camp_def_2 = "Avant-poste fortifié",
		camp_def_3 = "Citadelle bunker",
		camp_garrison_fmt = "Garnison : %d patates",
		camp_income_fmt = "Revenu : +%d / tour",
		camp_terrain_fmt = "Relief : %s",
		camp_status_ready = "Ligne prête pour l'assaut",
		camp_status_deep = "En territoire ennemi (pas de frontière)",
		camp_status_under_attack = "L'ENNEMI ATTAQUE LE SECTEUR !",
		camp_status_defend = "Ligne de défense alliée",
		camp_btn_attack = "ATTAQUER !",
		camp_btn_fortify = "FORTIFIER (%d )",
		camp_btn_max_fort = "DÉFENSE MAXIMALE",
		camp_btn_back = "MENU",
		camp_hint_bottom = "Cliquez sur un secteur pour voir les renseignements. La ligne dorée est la ligne de front.",
		camp_alert_siren = "ALERTE ! ASSAUT ENNEMI SUR LE SECTEUR #%02d !",

		-- Lobby
		lobby_title = "PARAMÈTRES DU COMBAT",
		lobby_subtitle = "Configurez la bataille par équipes",
		lbl_potatoes_count = "Patates par équipe :",
		lbl_mode = "Adversaire :",
		mode_bot_opt = "Contre un Bot",
		mode_human_opt = "Contre un Humain",
		lbl_skin_blue = "Chapeau des Bleus :",
		lbl_skin_red = "Chapeau des Rouges :",
		lbl_location = "Lieu :",
		lbl_relief = "Relief :",
		btn_start_battle = "AU COMBAT !",
		btn_back = "RETOUR",
		btn_buy = "ACHETER (%d)",
		btn_max = "MAXIMUM",
		level_format = "Niv. %d/%d",
		hint_controls = "Commandes : A / D — marcher | W / Espace — sauter | Q / clic gauche — arsenal\nTir : maintenez la souris/l'écran, visez l'ennemi et relâchez !",
		lang_btn = "LANGUE : FR",

		-- HUD
		turn_blue = "Tour : Patate (Bleus)",
		turn_red_bot = "Tour : Ordinateur (Rouges)",
		turn_red_pvp = "Tour : Joueur 2 (Rouges)",
		turn_red_pvp_bot = "Tour : Bot PvP (Rouges)",
		weapon_grenade = "PATATE CHAUDE",
		weapon_rifle = "BROCHETTE SNIPER",
		weapon_knife = "ÉPLUCHE-PATATES",
		weapon_molotov = "HUILE DE FRITURE",
		weapon_burst = "FRITO-MATIC",
		weapon_bazooka = "PURÉE-ZOOKA",
		weapon_shotgun = "RÂPE DE CUISINE",
		weapon_holy_grenade = "TUBERCULE DORÉ",
		weapon_beetle = "DÉBARQUEMENT DE DORYPHORES",
		weapon_drill = "FORET POTAGER",
		weapon_pepper = "MOULIN À PIMENT CHILI",
		weapon_garlic = "DYNAMITE À L'AIL",
		touch_left = "",
		touch_jump = "",
		touch_right = "",
		btn_pause = "MENU",
		btn_inventory = "ARMES",
		inventory_title = "ARSENAL D'ARMES",
		inventory_sub = "CHOISISSEZ UNE ARME POUR TIRER",
		ftue_status_concussed_title = "💫 ÉTOURDISSEMENT",
		ftue_status_concussed_desc = "Fait trembler la visée, réduit le temps et ralentit !",
		ftue_status_burning_title = "🔥 BRÛLURE",
		ftue_status_burning_desc = "Inflige 14 dégâts par tour et peut enflammer le sol !",
		ftue_status_poisoned_title = "🧪 POISON",
		ftue_status_poisoned_desc = "Inflige 10 dégâts par tour, ignorant les défenses !",
		ftue_status_glued_title = "🍯 COLLÉ",
		ftue_status_glued_desc = "Fixe la cible au sol : désactive les sauts et ralentit !",
		points_lbl = "Points : ",
		mission_format = "Arène %d",
		mode_bot = "Combat vs Bot",
		mode_pvp = "Partie 1 contre 1",
		mode_pvp_bots = "PvP 3x3 vs Bots",
		tutorial_hint = "Visez l'ennemi et relâchez pour tirer !",
		tutorial_sub = "Maintenez le toucher/la souris et tirez vers l'ennemi",
		cards_start_title = "CHOISISSEZ UN BONUS D'ARÈNE",
		cards_start_subtitle = "Choisissez une arme ou une amélioration pour cette arène",

		-- Game Over
		victory = "VICTOIRE !",
		defeat = "DÉFAITE !",
		draw = "ÉGALITÉ !",
		sub_victory = "L'équipe bleue des patates a écrasé l'adversaire !",
		sub_defeat = "Les patates rouges ont remporté la victoire !",
		sub_draw = "Toutes les patates sont devenues de la purée !",
		btn_rematch = "RECOMMENCER",
		btn_play_again = "REJOUER",
		btn_next_level = "ARÈNE SUIVANTE",
		btn_revive = "RESSUSCITER (+50 PV)",
		btn_shop = "BOUTIQUE DE CHAPEAUX",
		btn_menu = "MENU PRINCIPAL",
		achieve_bonus = "BONUS DE MAÎTRISE :",
		achieve_total = "TOTAL :",
		air_raid_warn = "RAID AÉRIEN !",
		debrief_title = "RAPPORT DE L'ÉTAT-MAJOR",
		debrief_sector_liberated = "SECTEUR %s LIBÉRÉ !",
		debrief_sub_liberated = "Le drapeau bleu est hissé ! Le secteur passe sous le contrôle du quartier général.",
		debrief_attack_repelled = "ATTAQUE REPOUSSÉE : %s !",
		debrief_sub_repelled = "L'assaut ennemi est écrasé ! La ligne de défense tient.",
		debrief_sector_lost = "SECTEUR %s PERDU !",
		debrief_sub_lost = "Les Rouges ont percé la défense. Le secteur est passé à l'ennemi.",
		debrief_assault_failed = "ASSAUT ÉCHOUÉ",
		debrief_sub_failed = "Le détachement d'assaut a subi des pertes et s'est replié à la base.",
		debrief_campaign_won = "ÎLE ENTIÈREMENT LIBÉRÉE !",
		debrief_sub_camp_won = "Les 18 secteurs sont sous le contrôle des Bleus ! Campagne gagnée !",
		debrief_campaign_lost = "CAMPAGNE PERDUE",
		debrief_sub_camp_lost = "Tous les points d'appui sont tombés. Le quartier général est évacué.",
		btn_return_hq = "RETOUR AU QG",
		frontline_minimap = "CARTE DE LA LIGNE DE FRONT",
		frontline_control_fmt = "Contrôle de l'île : %d / 18 (%d%%)",
		debrief_combat_report = "RAPPORT DE COMBAT",

		-- GUI extras
		wind_title = "VENT :",
		wind_unit = " m/s",
		name_you = "TOI",
		name_enemy = "ENNEMI",
		toast_pts_fmt = " +%d pts !",
		tut_tap_sling = "TIREZ EN ARRIÈRE, loin de l'ennemi, et relâchez pour tirer !",
		tut_tap_direct = "MAINTENEZ et TIREZ vers l'ennemi pour tirer !",
		tut_arena_sling = "Tirez en arrière et relâchez comme un lance-pierres pour tirer !",
		barracks_title = "CASERNE ET PROMOTIONS DE LA BANDE",
		barracks_stars = "Étoiles : ",
		barracks_buy_star = "+1 étoile pour 1000 pts",
		barracks_spud = "Patate #",
		barracks_stats_fmt = "PV : %d | Vit : %d%%",
		barracks_max = "CLASSE MAX\nVétéran",
		barracks_promote_fmt = "%s (%d étoiles)",
		barracks_slot_locked = "Emplacement verrouillé",
		barracks_unlock_fmt = "Débloquer une patate\n(%d %s)",
		barracks_unlock_first = "Débloquez d'abord\nla patate #3",
		star_one = "étoile",
		stars_few = "étoiles",
		stars_many = "étoiles",
		camp_btn_barracks = "CASERNE",
		ter_hills = "Collines",
		ter_flat = "Plaines",
		ter_canyon_bridge = "Canyon et Pont",
		ter_swiss_cheese = "Gruyère",
		ter_floating_islands = "Îles flottantes",
		ter_cavern = "Cavernes",
		ter_bunkers = "Bunkers",
		ter_islands = "Îles",
		ter_pyramid_temple = "Temple Pyramide",
		ter_twin_peaks = "Pics Jumeaux",
		ter_valley_caves = "Vallée des Cavernes",
		ter_crater_field = "Champ de Cratères",
		ter_mushroom_grove = "Bosquet de Champignons",
		insp_defense = "Défense : ",
		insp_repel = "REPOUSSER L'ASSAUT !",
		insp_enemy_base = "BASE ENNEMIE",
		go_ready_title = "VOUS ÊTES PRÊT !",
		go_ready_sub = "Entraînement terminé avec mention. Cible éliminée !",
		go_start_campaign = "LANCER LA CAMPAGNE",
		go_retry = "RÉESSAYER",
		go_legend_fmt = "BLEUS : %d ROUGES : %d",
		go_win_detail_fmt = "Secteur : %s • Garnison ennemie écrasée",
		go_win_front_fmt = "Fortifications : %s • Revenu de la base : +%s/tour",
		go_lose_detail_fmt = "Secteur : %s • Notre escouade a subi des pertes",
		go_lose_front_fmt = "État du secteur : %s • Tenu par l'ennemi",
		go_detail_default = "Combat terminé. Les résultats sont archivés.",
		go_front_default = "Prêt pour la prochaine bataille 100%",
		go_points_word = " POINTS",
		go_no_casualties = " (+1 sans pertes !)",
		go_bonus_fmt = " (Bonus +%s)",
		go_tip_keep = "Astuce : gardez toute l'escouade en vie pour gagner +1 étoile !",
		go_enemy_stronger = "L'ennemi était plus fort. Regroupez vos forces !",
		go_coins_word = "PIÈCES",
		go_new_hat = "NOUVEAU CHAPEAU DÉBLOQUÉ !",
		go_default_hat = "CASQUETTE DE COMBATTANT",
		go_hat_avail_fmt = "Chapeau « %s » disponible (%s pts) ! Appuyez sur « BOUTIQUE »",
		go_hat_progress_fmt = "%s / %s pour le chapeau « %s » (encore %s pts)",
		menu_campaign = "CARTE DE GUERRE (CAMPAGNE)",
		menu_quick = "COMBAT RAPIDE",
		menu_shop = "BOUTIQUE DE CHAPEAUX",
		menu_back = "RETOUR AU MENU",
		shop_points_lbl = "Vos points : ",
		shop_equipped = "ÉQUIPÉ",
		shop_equip = "ÉQUIPER",
		shop_locked_fmt = "VERROUILLÉ (%d)",
		-- Campaign+
		camp_plus_title_fmt = "CAMPAGNE+ %d",
		camp_plus_start_fmt = "LANCER LA CAMPAGNE+ %d",
		camp_plus_reward_fmt = "Prix de la victoire : pièces +%s, étoiles +%d",
		camp_plus_hint = "Ennemis plus forts, récompenses plus riches",
		-- Quick battle and daily challenge
		quick_custom = "Sur mesure",
		quick_diff_fmt = "Difficulté : %s, %dc%d",
		quick_diff_easy = "facile",
		quick_diff_normal = "normale",
		quick_diff_hard = "difficile",
		daily_title = "Défi du jour",
		daily_card_reward = "Gain : +%d et caisse d'acier",
		daily_card_streak = "Série de victoires : %d. Continuez !",
		daily_card_won = "Gagné ! Série : %d",
		daily_result_bonus = "Prime du jour reçue ! Série : %d",
		daily_result_claimed = "La prime du jour est déjà reçue",
		daily_result_retry = "Gagnez pour recevoir la prime du jour",
		daily_mod_storm = "Tempête",
		daily_mod_storm_desc = "Vent fort à chaque tour",
		daily_mod_grenades = "Grenades seules",
		daily_mod_grenades_desc = "Aucune autre arme",
		daily_mod_half_hp = "PV réduits",
		daily_mod_half_hp_desc = "Tout le monde a la moitié des PV",
		daily_mod_double_damage = "Dégâts doublés",
		daily_mod_double_damage_desc = "Les tirs frappent deux fois plus fort",
		daily_mod_crates = "Pluie de caisses",
		daily_mod_crates_desc = "Les largages ne cessent pas",
		daily_mod_big_blasts = "Grosses explosions",
		daily_mod_big_blasts_desc = "Cratères 50 % plus larges",
		skill_card_title_fmt = "Compétence : %s",
		skill_hint_touch = "Touchez avant de tirer. Le tour continue.",
		skill_hint_key = "Touche E ou le bouton avant de tirer. Le tour continue.",
		skill_useless = "Personne à soigner",
		skill_squad_fmt = "Compétence : %s (recharge %d)",
		-- battle HUD
		hud_turn_blue = "TOUR DES BLEUS",
		hud_turn_red = "TOUR DES ROUGES",
		hud_team_blue = "BLEUS",
		hud_team_red = "ROUGES",
		hud_no_dash = "De l'eau ! Pas de ruée",
		hud_leap_up = "De l'eau ! Saut vertical",
	},
	es = {
		-- Main Menu
		title = "GREAT POTATO WAR",
		subtitle = "Batalla de Patatas — Artillería por turnos",
		btn_campaign = "BATALLA",
		btn_battle = "BATALLA",
		btn_upgrades = "MEJORAS Y VENTAJAS",
		btn_quick_bot = "BATALLA RÁPIDA VS BOT",
		upgrades_title = "MEJORAS GLOBALES",

		-- Campaign Map
		camp_title = "MAPA DE GUERRA",
		camp_sectors_fmt = "Sectores: %d/%d (%d%%)",
		camp_supplies_fmt = "Suministros: %d",
		camp_turn_fmt = "Turno: %d",
		camp_recon_dossier = "DOSIER DE RECONOCIMIENTO",
		camp_owner_blue = "Control: AZULES",
		camp_owner_red = "Control: ROJOS",
		camp_def_fmt = "Defensa: %s (%s)",
		camp_def_1 = "Campamento de campaña",
		camp_def_2 = "Puesto fortificado",
		camp_def_3 = "Ciudadela búnker",
		camp_garrison_fmt = "Guarnición: %d patatas",
		camp_income_fmt = "Ingresos: +%d / turno",
		camp_terrain_fmt = "Relieve: %s",
		camp_status_ready = "Línea lista para el asalto",
		camp_status_deep = "En territorio enemigo (sin frontera)",
		camp_status_under_attack = "¡EL ENEMIGO ATACA EL SECTOR!",
		camp_status_defend = "Línea de defensa aliada",
		camp_btn_attack = "¡ATACAR!",
		camp_btn_fortify = "FORTIFICAR (%d )",
		camp_btn_max_fort = "DEFENSA MÁXIMA",
		camp_btn_back = "MENÚ",
		camp_hint_bottom = "Haz clic en un sector para ver el reconocimiento. La línea dorada es la línea del frente.",
		camp_alert_siren = "¡ALERTA! ¡ASALTO ENEMIGO AL SECTOR #%02d!",

		-- Lobby
		lobby_title = "AJUSTES DE BATALLA",
		lobby_subtitle = "Configura la batalla por equipos",
		lbl_potatoes_count = "Patatas por equipo:",
		lbl_mode = "Rival:",
		mode_bot_opt = "Contra Bot",
		mode_human_opt = "Contra Humano",
		lbl_skin_blue = "Sombrero de los Azules:",
		lbl_skin_red = "Sombrero de los Rojos:",
		lbl_location = "Lugar:",
		lbl_relief = "Relieve:",
		btn_start_battle = "¡A LA BATALLA!",
		btn_back = "ATRÁS",
		btn_buy = "COMPRAR (%d)",
		btn_max = "MÁXIMO",
		level_format = "Niv. %d/%d",
		hint_controls = "Controles: A / D — caminar | W / Espacio — saltar | Q / clic izquierdo — arsenal\nDisparo: mantén el ratón/pantalla, apunta al enemigo y suelta.",
		lang_btn = "IDIOMA: ES",

		-- HUD
		turn_blue = "Turno: Patata (Azules)",
		turn_red_bot = "Turno: Ordenador (Rojos)",
		turn_red_pvp = "Turno: Jugador 2 (Rojos)",
		turn_red_pvp_bot = "Turno: Bot PvP (Rojos)",
		weapon_grenade = "PATATA CALIENTE",
		weapon_rifle = "BROCHETA FRANCOTIRADORA",
		weapon_knife = "PELAPATATAS",
		weapon_molotov = "ACEITE DE FREÍR",
		weapon_burst = "FRI-AUTOMÁTICA",
		weapon_bazooka = "PURÉ-BAZUCA",
		weapon_shotgun = "RALLADOR DE COCINA",
		weapon_holy_grenade = "TUBÉRCULO DORADO",
		weapon_beetle = "DESEMBARCO DE ESCARABAJOS",
		weapon_drill = "TALADRO DE HUERTO",
		weapon_pepper = "MOLINILLO DE CHILE",
		weapon_garlic = "DINAMITA DE AJO",
		touch_left = "",
		touch_jump = "",
		touch_right = "",
		btn_pause = "MENÚ",
		btn_inventory = "ARMAS",
		inventory_title = "ARSENAL DE ARMAS",
		inventory_sub = "ELIGE UN ARMA PARA DISPARAR",
		ftue_status_concussed_title = "💫 ATURDIMIENTO",
		ftue_status_concussed_desc = "¡Desvía la puntería, reduce el turno y ralentiza!",
		ftue_status_burning_title = "🔥 QUEMADURA",
		ftue_status_burning_desc = "¡Inflige 14 de daño por turno y enciende el terreno!",
		ftue_status_poisoned_title = "🧪 VENENO",
		ftue_status_poisoned_desc = "¡Inflige 10 de daño por turno y corroe defensas!",
		ftue_status_glued_title = "🍯 PEGADO",
		ftue_status_glued_desc = "¡Fija al objetivo al suelo: desactiva saltos y frena!",
		points_lbl = "Puntos: ",
		mission_format = "Arena %d",
		mode_bot = "Batalla vs Bot",
		mode_pvp = "Partida 1 contra 1",
		mode_pvp_bots = "PvP 3x3 vs Bots",
		tutorial_hint = "¡Apunta al enemigo y suelta para disparar!",
		tutorial_sub = "Mantén la pantalla/el ratón y arrastra hacia el enemigo",
		cards_start_title = "ELIGE EL BONUS DE LA ARENA",
		cards_start_subtitle = "Elige un arma o una mejora para esta arena",

		-- Game Over
		victory = "¡VICTORIA!",
		defeat = "¡DERROTA!",
		draw = "¡EMPATE!",
		sub_victory = "¡El equipo azul de patatas aplastó al rival!",
		sub_defeat = "¡Las patatas rojas ganaron la batalla!",
		sub_draw = "¡Todas las patatas se convirtieron en puré!",
		btn_rematch = "EMPEZAR DE NUEVO",
		btn_play_again = "JUGAR OTRA VEZ",
		btn_next_level = "SIGUIENTE ARENA",
		btn_revive = "REVIVIR (+50 HP)",
		btn_shop = "TIENDA DE SOMBREROS",
		btn_menu = "MENÚ PRINCIPAL",
		achieve_bonus = "BONOS POR MAESTRÍA:",
		achieve_total = "TOTAL:",
		air_raid_warn = "¡ATAQUE AÉREO!",
		debrief_title = "PARTE DEL ESTADO MAYOR",
		debrief_sector_liberated = "¡SECTOR %s LIBERADO!",
		debrief_sub_liberated = "¡Bandera azul izada! El sector pasa al control del cuartel general.",
		debrief_attack_repelled = "ATAQUE REPELIDO: ¡%s!",
		debrief_sub_repelled = "¡Asalto enemigo aplastado! La línea de defensa resistió.",
		debrief_sector_lost = "¡SECTOR %s PERDIDO!",
		debrief_sub_lost = "Los Rojos rompieron la defensa. El sector pasó al enemigo.",
		debrief_assault_failed = "ASALTO FALLIDO",
		debrief_sub_failed = "El pelotón de asalto sufrió bajas y se retiró a la base.",
		debrief_campaign_won = "¡ISLA COMPLETAMENTE LIBERADA!",
		debrief_sub_camp_won = "¡Los 18 sectores están bajo control de los Azules! ¡Campaña ganada!",
		debrief_campaign_lost = "CAMPAÑA PERDIDA",
		debrief_sub_camp_lost = "Todos los puntos de apoyo cayeron. El cuartel general fue evacuado.",
		btn_return_hq = "VOLVER AL CUARTEL",
		frontline_minimap = "MAPA DE LA LÍNEA DEL FRENTE",
		frontline_control_fmt = "Control de la isla: %d / 18 (%d%%)",
		debrief_combat_report = "PARTE DE COMBATE",

		-- GUI extras
		wind_title = "VIENTO:",
		wind_unit = " m/s",
		name_you = "TÚ",
		name_enemy = "ENEMIGO",
		toast_pts_fmt = " +%d pts!",
		tut_tap_sling = "TIRA HACIA ATRÁS, lejos del enemigo, y suelta para disparar.",
		tut_tap_direct = "MANTÉN y ARRASTRA hacia el enemigo para disparar.",
		tut_arena_sling = "Tira hacia atrás y suelta como un tirachinas para disparar.",
		barracks_title = "CUARTEL Y ASCENSOS DE LA BANDA",
		barracks_stars = "Estrellas: ",
		barracks_buy_star = "+1 estrella por 1000 pts",
		barracks_spud = "Patata #",
		barracks_stats_fmt = "HP: %d | Vel: %d%%",
		barracks_max = "CLASE MÁX.\nVeterana",
		barracks_promote_fmt = "%s (%d estrellas)",
		barracks_slot_locked = "Espacio bloqueado",
		barracks_unlock_fmt = "Desbloquear patata\n(%d %s)",
		barracks_unlock_first = "Desbloquea primero\nla patata #3",
		star_one = "estrella",
		stars_few = "estrellas",
		stars_many = "estrellas",
		camp_btn_barracks = "CUARTEL",
		ter_hills = "Colinas",
		ter_flat = "Llanura",
		ter_canyon_bridge = "Cañón y Puente",
		ter_swiss_cheese = "Queso Suizo",
		ter_floating_islands = "Islas Flotantes",
		ter_cavern = "Cavernas",
		ter_bunkers = "Búnkeres",
		ter_islands = "Islas",
		ter_pyramid_temple = "Templo Pirámide",
		ter_twin_peaks = "Picos Gemelos",
		ter_valley_caves = "Cavernas del Valle",
		ter_crater_field = "Campo de Cráteres",
		ter_mushroom_grove = "Bosque de Setas",
		insp_defense = "Defensa: ",
		insp_repel = "¡REPELER EL ASALTO!",
		insp_enemy_base = "BASE ENEMIGA",
		go_ready_title = "¡ESTÁS LISTO!",
		go_ready_sub = "Entrenamiento completado con honores. ¡Objetivo eliminado!",
		go_start_campaign = "INICIAR CAMPAÑA",
		go_retry = "REINTENTAR",
		go_legend_fmt = "AZULES: %d ROJOS: %d",
		go_win_detail_fmt = "Sector: %s • Guarnición enemiga aplastada",
		go_win_front_fmt = "Fortificaciones: %s • Ingresos de la base: +%s/turno",
		go_lose_detail_fmt = "Sector: %s • Nuestro pelotón sufrió bajas",
		go_lose_front_fmt = "Estado del sector: %s • En manos del enemigo",
		go_detail_default = "Combate terminado. Registros archivados.",
		go_front_default = "Listo para la próxima batalla 100%",
		go_points_word = " PUNTOS",
		go_no_casualties = " (+1 sin bajas!)",
		go_bonus_fmt = " (Bono +%s)",
		go_tip_keep = "Consejo: ¡mantén vivo a todo el pelotón para ganar +1 estrella!",
		go_enemy_stronger = "El enemigo era más fuerte. ¡Reagrupa tus fuerzas!",
		go_coins_word = "MONEDAS",
		go_new_hat = "¡NUEVO SOMBRERO DESBLOQUEADO!",
		go_default_hat = "GORRA DE COMBATE",
		go_hat_avail_fmt = "¡Sombrero '%s' disponible (%s pts)! Pulsa 'TIENDA'",
		go_hat_progress_fmt = "%s / %s para el sombrero '%s' (faltan %s pts)",
		menu_campaign = "MAPA DE GUERRA (CAMPAÑA)",
		menu_quick = "BATALLA RÁPIDA",
		menu_shop = "TIENDA DE SOMBREROS",
		menu_back = "VOLVER AL MENÚ",
		shop_points_lbl = "Tus puntos: ",
		shop_equipped = "EQUIPADO",
		shop_equip = "EQUIPAR",
		shop_locked_fmt = "BLOQUEADO (%d)",
		-- Campaign+
		camp_plus_title_fmt = "CAMPAÑA+ %d",
		camp_plus_start_fmt = "EMPEZAR CAMPAÑA+ %d",
		camp_plus_reward_fmt = "Premio de victoria: monedas +%s, estrellas +%d",
		camp_plus_hint = "Enemigos más fuertes, premios mayores",
		-- Quick battle and daily challenge
		quick_custom = "A tu medida",
		quick_diff_fmt = "Dificultad: %s, %dv%d",
		quick_diff_easy = "fácil",
		quick_diff_normal = "normal",
		quick_diff_hard = "difícil",
		daily_title = "Reto del día",
		daily_card_reward = "Premio: +%d y caja de acero",
		daily_card_streak = "Racha de victorias: %d. ¡Sigue!",
		daily_card_won = "¡Ganado! Racha: %d",
		daily_result_bonus = "¡Premio del día cobrado! Racha: %d",
		daily_result_claimed = "El premio de hoy ya está cobrado",
		daily_result_retry = "Gana para llevarte el premio del día",
		daily_mod_storm = "Vendaval",
		daily_mod_storm_desc = "Viento fuerte en cada turno",
		daily_mod_grenades = "Solo granadas",
		daily_mod_grenades_desc = "Sin otras armas",
		daily_mod_half_hp = "Media vida",
		daily_mod_half_hp_desc = "Todos con la mitad de vida",
		daily_mod_double_damage = "Daño doble",
		daily_mod_double_damage_desc = "Los disparos pegan el doble",
		daily_mod_crates = "Lluvia de cajas",
		daily_mod_crates_desc = "Las cajas no dejan de caer",
		daily_mod_big_blasts = "Explosiones enormes",
		daily_mod_big_blasts_desc = "Cráteres un 50 % más anchos",
		skill_card_title_fmt = "Habilidad: %s",
		skill_hint_touch = "Tócalo antes de disparar. El turno sigue.",
		skill_hint_key = "Tecla E o el botón antes de disparar. El turno sigue.",
		skill_useless = "No hay a quién curar",
		skill_squad_fmt = "Habilidad: %s (recarga %d)",
		-- battle HUD
		hud_turn_blue = "TURNO AZUL",
		hud_turn_red = "TURNO ROJO",
		hud_team_blue = "AZUL",
		hud_team_red = "ROJO",
		hud_no_dash = "¡Agua! Sin embestida",
		hud_leap_up = "¡Agua! Salto vertical",
	},
	tr = {
		-- Main Menu
		title = "GREAT POTATO WAR",
		subtitle = "Patates Savaşı — Sıra Tabanlı Topçu",
		btn_campaign = "SAVAŞ",
		btn_battle = "SAVAŞ",
		btn_upgrades = "GELİŞTİRMELER VE BONUSLAR",
		btn_quick_bot = "HIZLI SAVAŞ VS BOT",
		upgrades_title = "GENEL GELİŞTİRMELER",

		-- Campaign Map
		camp_title = "SAVAŞ HARİTASI",
		camp_sectors_fmt = "Sektörler: %d/%d (%d%%)",
		camp_supplies_fmt = "Erzak: %d",
		camp_turn_fmt = "Tur: %d",
		camp_recon_dossier = "KEŞİF DOSYASI",
		camp_owner_blue = "Kontrol: MAVİLER",
		camp_owner_red = "Kontrol: KIRMIZILAR",
		camp_def_fmt = "Savunma: %s (%s)",
		camp_def_1 = "Sahra kampı",
		camp_def_2 = "Tahkim edilmiş karakol",
		camp_def_3 = "Sığınak kalesi",
		camp_garrison_fmt = "Garnizon: %d patates",
		camp_income_fmt = "Gelir: +%d / tur",
		camp_terrain_fmt = "Arazi: %s",
		camp_status_ready = "Hat saldırıya hazır",
		camp_status_deep = "Düşman arkasında (sınır yok)",
		camp_status_under_attack = "DÜŞMAN SEKTÖRE SALDIRIYOR!",
		camp_status_defend = "Müttefik savunma hattı",
		camp_btn_attack = "SALDIR!",
		camp_btn_fortify = "TAHKİM ET (%d )",
		camp_btn_max_fort = "AZAMİ SAVUNMA",
		camp_btn_back = "MENÜ",
		camp_hint_bottom = "Keşif bilgisi için bir sektöre tıklayın. Altın çizgi cephe hattıdır.",
		camp_alert_siren = "ALARM! #%02d NUMARALI SEKTÖRE DÜŞMAN HÜCUMU!",

		-- Lobby
		lobby_title = "SAVAŞ AYARLARI",
		lobby_subtitle = "Takım savaşı ayarlarını yapın",
		lbl_potatoes_count = "Takımdaki patates sayısı:",
		lbl_mode = "Rakip:",
		mode_bot_opt = "Bota Karşı",
		mode_human_opt = "İnsana Karşı",
		lbl_skin_blue = "Mavilerin Şapkası:",
		lbl_skin_red = "Kırmızıların Şapkası:",
		lbl_location = "Konum:",
		lbl_relief = "Arazi:",
		btn_start_battle = "SAVAŞA!",
		btn_back = "GERİ",
		btn_buy = "SATIN AL (%d)",
		btn_max = "AZAMİ",
		level_format = "Sv. %d/%d",
		hint_controls = "Kontroller: A / D — yürü | W / Boşluk — zıpla | Q / sol tık — cephanelik\nAtış: fareyi/ekranı basılı tutun, düşmana nişan alın ve bırakın!",
		lang_btn = "DİL: TR",

		-- HUD
		turn_blue = "Sıra: Patates (Mavi)",
		turn_red_bot = "Sıra: Bilgisayar (Kırmızı)",
		turn_red_pvp = "Sıra: Oyuncu 2 (Kırmızı)",
		turn_red_pvp_bot = "Sıra: PvP Bot (Kırmızı)",
		weapon_grenade = "SICAK PATATES",
		weapon_rifle = "ŞİŞ KESKİN NİŞANCI",
		weapon_knife = "PATATES SOYACAĞI",
		weapon_molotov = "KIZARTMA YAĞI",
		weapon_burst = "KIZARTMATİK",
		weapon_bazooka = "PÜRE-BAZUKA",
		weapon_shotgun = "MUTFAK RENDESİ",
		weapon_holy_grenade = "ALTIN YUMRU",
		weapon_beetle = "BÖCEK ÇIKARMASI",
		weapon_drill = "BAHÇE MATKABI",
		weapon_pepper = "ACI BİBER DEĞİRMENİ",
		weapon_garlic = "SARIMSAK DİNAMİTİ",
		touch_left = "",
		touch_jump = "",
		touch_right = "",
		btn_pause = "MENÜ",
		btn_inventory = "SİLAHLAR",
		inventory_title = "SİLAH CEPHANELİĞİ",
		inventory_sub = "ATIŞ İÇİN BİR SİLAH SEÇİN",
		ftue_status_concussed_title = "💫 SERSEMLETME",
		ftue_status_concussed_desc = "Nişanı bozar, tur süresini kısaltır ve yavaşlatır!",
		ftue_status_burning_title = "🔥 YANIK",
		ftue_status_burning_desc = "Her tur 14 hasar verir ve çevredeki araziyi yakar!",
		ftue_status_poisoned_title = "🧪 ZEHİR",
		ftue_status_poisoned_desc = "Her tur 10 hasar vererek zırhı ve savunmayı eritir!",
		ftue_status_glued_title = "🍯 YAPIŞKAN",
		ftue_status_glued_desc = "Hedefi yere yapıştırır: zıplamayı kapatır ve yavaşlatır!",
		points_lbl = "Puan: ",
		mission_format = "Arena %d",
		mode_bot = "Bota Karşı Savaş",
		mode_pvp = "1'e 1 Oyun",
		mode_pvp_bots = "PvP 3x3 vs Botlar",
		tutorial_hint = "Düşmana nişan alın ve ateş etmek için bırakın!",
		tutorial_sub = "Dokunmayı/fareyi basılı tutun ve düşmana doğru çekin",
		cards_start_title = "ARENA BONUSUNU SEÇİN",
		cards_start_subtitle = "Bu arena için bir silah veya güçlendirme seçin",

		-- Game Over
		victory = "ZAFER!",
		defeat = "YENİLGİ!",
		draw = "BERABERLİK!",
		sub_victory = "Mavi patates takımı rakibi ezdi!",
		sub_defeat = "Kırmızı patatesler kazandı!",
		sub_draw = "Tüm patatesler püreye döndü!",
		btn_rematch = "BAŞTAN BAŞLA",
		btn_play_again = "TEKRAR OYNA",
		btn_next_level = "SONRAKİ ARENA",
		btn_revive = "CANLAN (+50 HP)",
		btn_shop = "ŞAPKA MAĞAZASI",
		btn_menu = "ANA MENÜ",
		achieve_bonus = "USTALIK BONUSLARI:",
		achieve_total = "TOPLAM:",
		air_raid_warn = "HAVA SALDIRISI!",
		debrief_title = "GENELKURMAY SAVAŞ RAPORU",
		debrief_sector_liberated = "%s SEKTÖRÜ KURTARILDI!",
		debrief_sub_liberated = "Mavi bayrak çekildi! Sektör karargâh kontrolüne geçti.",
		debrief_attack_repelled = "SALDIRI PÜSKÜRTÜLDÜ: %s!",
		debrief_sub_repelled = "Düşman hücumu ezildi! Hat savunması dayandı.",
		debrief_sector_lost = "%s SEKTÖRÜ KAYBEDİLDİ!",
		debrief_sub_lost = "Kırmızılar savunmayı yardı. Sektör düşmana geçti.",
		debrief_assault_failed = "HÜCUM BAŞARISIZ",
		debrief_sub_failed = "Hücum birliği kayıp verdi ve üsse çekildi.",
		debrief_campaign_won = "ADA TAMAMEN KURTARILDI!",
		debrief_sub_camp_won = "18 sektörün hepsi Mavilerin kontrolünde! Kampanya kazanıldı!",
		debrief_campaign_lost = "KAMPANYA KAYBEDİLDİ",
		debrief_sub_camp_lost = "Tüm dayanak noktaları düştü. Karargâh tahliye edildi.",
		btn_return_hq = "KARARGÂHA DÖN",
		frontline_minimap = "CEPHE HATTI HARİTASI",
		frontline_control_fmt = "Ada kontrolü: %d / 18 (%d%%)",
		debrief_combat_report = "SAVAŞ RAPORU",

		-- GUI extras
		wind_title = "RÜZGÂR:",
		wind_unit = " m/sn",
		name_you = "SEN",
		name_enemy = "DÜŞMAN",
		toast_pts_fmt = " +%d puan!",
		tut_tap_sling = "DÜŞMANDAN UZAĞA GERİ ÇEKİN ve ateş etmek için bırakın!",
		tut_tap_direct = "BASILI TUTUN ve ateş etmek için düşmana doğru ÇEKİN!",
		tut_arena_sling = "Sapan gibi geri çekin ve ateş etmek için bırakın!",
		barracks_title = "KIŞLA VE ÇETE TERFİLERİ",
		barracks_stars = "Yıldız: ",
		barracks_buy_star = "1000 puana +1 yıldız",
		barracks_spud = "Patates #",
		barracks_stats_fmt = "HP: %d | Hız: %d%%",
		barracks_max = "AZAMİ SINIF\nGazi",
		barracks_promote_fmt = "%s (%d yıldız)",
		barracks_slot_locked = "Yuva kilitli",
		barracks_unlock_fmt = "Patatesi aç\n(%d %s)",
		barracks_unlock_first = "Önce 3. patatesi\naçın",
		star_one = "yıldız",
		stars_few = "yıldız",
		stars_many = "yıldız",
		camp_btn_barracks = "KIŞLA",
		ter_hills = "Tepeler",
		ter_flat = "Ovalık",
		ter_canyon_bridge = "Kanyon ve Köprü",
		ter_swiss_cheese = "İsviçre Peyniri",
		ter_floating_islands = "Yüzen Adalar",
		ter_cavern = "Mağaralar",
		ter_bunkers = "Sığınaklar",
		ter_islands = "Adalar",
		ter_pyramid_temple = "Piramit Tapınağı",
		ter_twin_peaks = "İkiz Zirveler",
		ter_valley_caves = "Vadi Mağaraları",
		ter_crater_field = "Krater Alanı",
		ter_mushroom_grove = "Mantar Korusu",
		insp_defense = "Savunma: ",
		insp_repel = "HÜCUMU PÜSKÜRT!",
		insp_enemy_base = "DÜŞMAN ÜSSÜ",
		go_ready_title = "HAZIRSIN!",
		go_ready_sub = "Eğitim başarıyla tamamlandı. Hedef etkisiz hale getirildi!",
		go_start_campaign = "KAMPANYAYI BAŞLAT",
		go_retry = "TEKRAR DENE",
		go_legend_fmt = "MAVİ: %d KIRMIZI: %d",
		go_win_detail_fmt = "Sektör: %s • Düşman garnizonu ezildi",
		go_win_front_fmt = "Tahkimat: %s • Üs geliri: +%s/tur",
		go_lose_detail_fmt = "Sektör: %s • Birliğimiz kayıp verdi",
		go_lose_front_fmt = "Sektör durumu: %s • Düşman elinde",
		go_detail_default = "Savaş bitti. Kayıtlar arşivlendi.",
		go_front_default = "Sonraki savaşa hazır 100%",
		go_points_word = " PUAN",
		go_no_casualties = " (+1 kayıpsız!)",
		go_bonus_fmt = " (Bonus +%s)",
		go_tip_keep = "İpucu: +1 yıldız bonusu için tüm birlik üyelerini hayatta tutun!",
		go_enemy_stronger = "Düşman daha güçlüydü. Güçlerinizi yeniden toplayın!",
		go_coins_word = "MADENİ PARA",
		go_new_hat = "YENİ ŞAPKA AÇILDI!",
		go_default_hat = "SAVAŞÇI KASKETİ",
		go_hat_avail_fmt = "'%s' şapkası alınabilir (%s puan)! 'MAĞAZA'ya basın",
		go_hat_progress_fmt = "%s / %s '%s' şapkasına (%s puan kaldı)",
		menu_campaign = "SAVAŞ HARİTASI (KAMPANYA)",
		menu_quick = "HIZLI SAVAŞ",
		menu_shop = "ŞAPKA MAĞAZASI",
		menu_back = "MENÜYE DÖN",
		shop_points_lbl = "Puanlarınız: ",
		shop_equipped = "KUŞANILDI",
		shop_equip = "KUŞAN",
		shop_locked_fmt = "KİLİTLİ (%d)",
		-- Campaign+
		camp_plus_title_fmt = "SEFER+ %d",
		camp_plus_start_fmt = "SEFER+ %d BAŞLAT",
		camp_plus_reward_fmt = "Zafer ödülü: jeton +%s, yıldız +%d",
		camp_plus_hint = "Daha güçlü düşmanlar, daha büyük ödüller",
		-- Quick battle and daily challenge
		quick_custom = "Özel oyun",
		quick_diff_fmt = "Zorluk: %s, %dv%d",
		quick_diff_easy = "kolay",
		quick_diff_normal = "normal",
		quick_diff_hard = "zor",
		daily_title = "Günün meydan okuması",
		daily_card_reward = "Ödül: +%d ve çelik sandık",
		daily_card_streak = "Galibiyet serisi: %d. Devam et!",
		daily_card_won = "Kazandın! Seri: %d",
		daily_result_bonus = "Günlük ödül alındı! Galibiyet serisi: %d",
		daily_result_claimed = "Bugünün ödülü zaten alındı",
		daily_result_retry = "Günün ödülü için kazan",
		daily_mod_storm = "Fırtına",
		daily_mod_storm_desc = "Her turda sert rüzgâr",
		daily_mod_grenades = "Sadece el bombası",
		daily_mod_grenades_desc = "Başka silah yok",
		daily_mod_half_hp = "Yarım can",
		daily_mod_half_hp_desc = "Herkesin canı yarıda",
		daily_mod_double_damage = "Çift hasar",
		daily_mod_double_damage_desc = "Atışlar iki kat vurur",
		daily_mod_crates = "Sandık yağmuru",
		daily_mod_crates_desc = "Sandıklar durmadan düşer",
		daily_mod_big_blasts = "Dev patlamalar",
		daily_mod_big_blasts_desc = "Kraterler yüzde 50 daha geniş",
		skill_card_title_fmt = "Yetenek: %s",
		skill_hint_touch = "Ateşten önce dokun. Turun devam eder.",
		skill_hint_key = "Ateşten önce E tuşu ya da düğme. Turun devam eder.",
		skill_useless = "İyileştirilecek kimse yok",
		skill_squad_fmt = "Yetenek: %s (bekleme %d)",
		-- battle HUD
		hud_turn_blue = "SIRA MAVİDE",
		hud_turn_red = "SIRA KIRMIZIDA",
		hud_team_blue = "MAVİ",
		hud_team_red = "KIRMIZI",
		hud_no_dash = "Su! Atılma yok",
		hud_leap_up = "Su! Dik zıplama",
	},
}

-- Texts of the midcore interface live side by side per key in lua_modules/strings.lua
for key, map in pairs(require("lua_modules.strings")) do
	for lang, text in pairs(map) do
		if dictionary[lang] then
			dictionary[lang][key] = text
		end
	end
end

-- Native language names for the language selector
M.LANG_NAMES = { en = "English", ru = "Русский", pt = "Português", fr = "Français", es = "Español", tr = "Türkçe" }

-- Detect language from saved preference, platform SDK (Playgama, Yandex, Poki), URL, browser, or system settings
function M.detect_language()
	-- 1. Check if user previously saved a manual language preference in settings
	local saved_lang = nil
	pcall(function()
		local player_profile = require("lua_modules.player_profile")
		if player_profile and player_profile.get_language then
			saved_lang = player_profile.get_language()
		end
	end)
	if saved_lang and supported[saved_lang] then
		M.current_lang = saved_lang
		print(">>> I18N: Using saved language preference:", M.current_lang)
		return M.current_lang
	end

	-- 2. Query centralized SDK module (main/sdk.lua)
	local detected_lang = nil
	pcall(function()
		local sdk = require("main.sdk")
		if sdk and sdk.get_language_code then
			local code = sdk.get_language_code()
			if code and supported[code] then
				detected_lang = code
				print(">>> I18N: Detected via main.sdk.get_language_code():", detected_lang)
			end
		end
	end)

	if detected_lang and supported[detected_lang] then
		M.current_lang = detected_lang
		print(">>> I18N: Active auto-detected language from SDK:", M.current_lang)
		return M.current_lang
	end

	-- 3. Query Playgama Bridge Lua binding directly if SDK didn't return
	if not detected_lang and _G.bridge and _G.bridge.platform and _G.bridge.platform.language then
		pcall(function()
			local bl = _G.bridge.platform.language()
			if bl and type(bl) == "string" and bl ~= "" then
				detected_lang = bl
				print(">>> I18N: Detected from bridge.platform.language():", detected_lang)
			end
		end)
	end

	-- 4. Query Defold poki_sdk native extension
	if not detected_lang and _G.poki_sdk then
		pcall(function()
			if _G.poki_sdk.get_language then
				local pl = _G.poki_sdk.get_language()
				if pl and type(pl) == "string" and pl ~= "" then
					detected_lang = pl
					print(">>> I18N: Detected from poki_sdk.get_language:", detected_lang)
				end
			end
			if not detected_lang and _G.poki_sdk.get_url_param then
				local up = _G.poki_sdk.get_url_param("lang") or _G.poki_sdk.get_url_param("locale") or _G.poki_sdk.get_url_param("language")
				if up and type(up) == "string" and up ~= "" then
					detected_lang = up
					print(">>> I18N: Detected from poki_sdk.get_url_param:", detected_lang)
				end
			end
		end)
	end

	-- 5. Query HTML5 / Web platform bridges (Playgama, Yandex, Poki, URL params, navigator)
	if not detected_lang and html5 and html5.run then
		pcall(function()
			local js_lang = html5.run([[(function() {
				try {
					// 1. Playgama Bridge
					var b = window.bridge || window.playgamaBridge;
					if (b && b.platform) {
						if (typeof b.platform.language === 'function') {
							var bl = b.platform.language();
							if (bl && typeof bl === 'string' && bl.length >= 2) return bl;
						}
						if (typeof b.platform.language === 'string' && b.platform.language.length >= 2) {
							return b.platform.language;
						}
					}
					// 2. Yandex Games SDK direct
					if (window.ysdk && window.ysdk.environment && window.ysdk.environment.i18n && window.ysdk.environment.i18n.lang) {
						return window.ysdk.environment.i18n.lang;
					}
					// 3. Poki SDK
					if (typeof PokiSDK !== 'undefined') {
						if (typeof PokiSDK.getLanguage === 'function') {
							var pl = PokiSDK.getLanguage();
							if (pl && typeof pl === 'string' && pl.length >= 2) return pl;
						}
						if (typeof PokiSDK.getURLParam === 'function') {
							var up = PokiSDK.getURLParam('lang') || PokiSDK.getURLParam('locale') || PokiSDK.getURLParam('language');
							if (up && typeof up === 'string' && up.length >= 2) return up;
						}
					}
					// 4. URL parameters (Yandex, VK, Poki, CrazyGames etc.)
					if (window.location && window.location.search) {
						var sp = new URLSearchParams(window.location.search);
						var ql = sp.get('lang') || sp.get('locale') || sp.get('language') || sp.get('poki_lang') || sp.get('yandex_lang');
						if (ql && typeof ql === 'string' && ql.length >= 2) return ql;
					}
					// 5. Browser / device language
					if (navigator.language || navigator.userLanguage) {
						return navigator.language || navigator.userLanguage;
					}
					if (navigator.languages && navigator.languages.length > 0) {
						return navigator.languages[0];
					}
				} catch(e) {}
				return '';
			})()]])
			if js_lang and type(js_lang) == "string" and js_lang ~= "" then
				detected_lang = js_lang
				print(">>> I18N: Detected from HTML5 bridge/platform:", detected_lang)
			end
		end)
	end

	-- 6. Defold sys.get_sys_info fallback (mobile / desktop)
	if not detected_lang then
		pcall(function()
			local sinfo = sys.get_sys_info()
			if sinfo and sinfo.device_language and sinfo.device_language ~= "" then
				detected_lang = sinfo.device_language
				print(">>> I18N: Detected from sys.get_sys_info:", detected_lang)
			end
		end)
	end

	-- 7. Evaluate and normalize detected language
	if detected_lang and type(detected_lang) == "string" and detected_lang ~= "" then
		local lower = string.lower(detected_lang)
		local code = string.sub(lower, 1, 2)
		if code == "ru" or code == "be" or code == "uk" or code == "kk" then
			code = "ru"
		elseif code == "pt" then
			code = "pt"
		elseif code == "fr" then
			code = "fr"
		elseif code == "es" then
			code = "es"
		elseif code == "tr" then
			code = "tr"
		elseif code == "en" then
			code = "en"
		end
		if supported[code] then
			M.current_lang = code
			print(">>> I18N: Active auto-detected language:", M.current_lang, "(from raw:", detected_lang .. ")")
			return M.current_lang
		end
	end

	-- 8. Standard Global Default: English
	M.current_lang = M.LANG_EN
	print(">>> I18N: Defaulting to standard English:", M.current_lang)
	return M.current_lang
end

function M.set_lang(lang_code)
	if supported[lang_code] then
		M.current_lang = lang_code
		pcall(function()
			require("main.gameanalytics").set_dimension_03(lang_code)
		end)
		pcall(function()
			local player_profile = require("lua_modules.player_profile")
			if player_profile and player_profile.set_language then
				player_profile.set_language(lang_code)
			end
		end)
	end
end

-- Cycles through all supported languages
function M.toggle_lang()
	local idx = 1
	for i, code in ipairs(M.LANGS) do
		if code == M.current_lang then idx = i break end
	end
	M.set_lang(M.LANGS[idx % #M.LANGS + 1])
	return M.current_lang
end

-- Picks the value for the current language from a map like { ru = "...", en = "...", pt = "..." }.
-- Falls back to English, then to any value present.
function M.pick(map)
	local v = map[M.current_lang] or map.en
	if v == nil then
		for _, code in ipairs(M.LANGS) do
			if map[code] ~= nil then return map[code] end
		end
	end
	return v
end

-- Reads a localized field from a table with suffixed keys: field(t, "name") -> t.name_<lang>.
-- The unsuffixed key (t.name) holds the Russian text, so it is the fallback for "ru" and the last resort for others.
function M.field(tbl, base)
	if not tbl then return "" end
	local v
	if M.current_lang == M.LANG_RU then
		v = tbl[base .. "_ru"] or tbl[base] or tbl[base .. "_en"]
	else
		v = tbl[base .. "_" .. M.current_lang] or tbl[base .. "_en"] or tbl[base]
	end
	if v == nil then return "" end
	return v
end

function M.t(key, ...)
	local dict = dictionary[M.current_lang] or dictionary.en
	local text = dict[key] or dictionary.en[key] or key
	if select("#", ...) > 0 then
		local ok, formatted = pcall(string.format, text, ...)
		if ok then
			return formatted
		end
	end
	return text
end

-- Initialize language detection automatically on module load
M.detect_language()

return M
