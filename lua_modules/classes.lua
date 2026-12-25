-- lua_modules/classes.lua
-- Potato Archetypes and Class Tree for Potato War
-- Provides base stats (HP, mass, speed), arsenal configurations, and class active skills.

local M = {}

M.DEFAULT_CLASS_ID = "recruit"

M.CLASSES = {
	-- 0. Базовый класс (новобранец) - начальный класс для всех картошек
	recruit = {
		id = "recruit",
		name = "Новобранец",
		name_en = "Recruit",
		name_pt = "Recruta",
		name_fr = "Recrue",
		name_es = "Recluta",
		name_tr = "Acemi",
		branch = "base",
		tier = 0,
		star_cost = 0,
		parent_class = nil,
		desc = "Базовый универсальный боец. Надежен, неприхотлив и готов ко всему.",
		desc_en = "A basic all-round fighter. Reliable, undemanding and ready for anything.",
		desc_pt = "Um combatente básico e versátil. Confiável, sem frescuras e pronto para tudo.",
		desc_fr = "Un combattant polyvalent de base. Fiable, sans chichis et prêt à tout.",
		desc_es = "Un combatiente básico y versátil. Fiable, sin exigencias y listo para todo.",
		desc_tr = "Temel, çok yönlü bir savaşçı. Güvenilir, gösterişsiz ve her şeye hazır.",
		stats = {
			base_hp = 100,
			max_hp = 100,
			mass = 1.0,
			walk_speed_mult = 1.0,
			jump_mult = 1.0,
		},
		base_arsenal = {
			grenade = -1,
			bazooka = 2,
			knife = 3,
		},
		active_skill = {
			id = "sprint",
			name = "Марш-бросок",
			name_en = "Sprint Dash",
			name_pt = "Arrancada",
			name_fr = "Sprint Éclair",
			name_es = "Carrera Relámpago",
			name_tr = "Hızlı Koşu",
			desc = "+40% скорости и импульса прыжка на текущий ход",
			desc_en = "+40% speed and jump impulse for the current turn",
			desc_pt = "+40% de velocidade e impulso de salto no turno atual",
			desc_fr = "+40 % de vitesse et d'impulsion de saut pour le tour en cours",
			desc_es = "+40 % de velocidad e impulso de salto durante el turno actual",
			desc_tr = "Bu tur için %40 hız ve zıplama itkisi",
			cooldown_turns = 2,
			icon = "hand",
			effect_type = "mobility",
		},
	},

	-- Ветвь 1: ШТУРМОВИК
	assault = {
		id = "assault",
		name = "Штурмовик",
		name_en = "Assault",
		name_pt = "Assalto",
		name_fr = "Assaut",
		name_es = "Asalto",
		name_tr = "Saldırı",
		branch = "assault",
		tier = 1,
		star_cost = 2,
		parent_class = "recruit",
		desc = "Мастер ближнего и среднего боя с автоматическим картофельным оружием.",
		desc_en = "A master of close and mid-range combat with automatic potato weapons.",
		desc_pt = "Mestre do combate de curta e média distância com armas automáticas de batata.",
		desc_fr = "Un maître du combat rapproché et à moyenne portée, armé de patates automatiques.",
		desc_es = "Maestro del combate cercano y medio con armas de patata automáticas.",
		desc_tr = "Otomatik patates silahlarıyla yakın ve orta mesafe dövüşün ustası.",
		stats = {
			base_hp = 110,
			max_hp = 110,
			mass = 1.05,
			walk_speed_mult = 1.05,
			jump_mult = 1.0,
		},
		base_arsenal = {
			grenade = -1,
			burst = 4,
			shotgun = 3,
			knife = 2,
		},
		active_skill = {
			id = "rapid_fire",
			name = "Шквал огня",
			name_en = "Rapid Fire",
			name_pt = "Rajada",
			name_fr = "Tir Rapide",
			name_es = "Ráfaga",
			name_tr = "Seri Ateş",
			desc = "+1 очередь автомата; в этот ход в очереди 4 выстрела вместо 3",
			desc_en = "+1 fry-gun burst, and this turn a burst fires 4 rounds instead of 3",
			desc_pt = "+1 rajada da automática; neste turno cada rajada dispara 4 tiros em vez de 3",
			desc_fr = "+1 rafale de l'automatique ; ce tour, chaque rafale tire 4 coups au lieu de 3",
			desc_es = "+1 ráfaga de la automática; este turno cada ráfaga dispara 4 tiros en vez de 3",
			desc_tr = "Otomatiğe +1 seri; bu tur her seri 3 yerine 4 mermi atar",
			cooldown_turns = 3,
			icon = "rifle",
			effect_type = "offensive",
		},
	},

	assault_2 = {
		id = "assault_2",
		name = "Штурмовик II",
		name_en = "Assault II",
		name_pt = "Assalto II",
		name_fr = "Assaut II",
		name_es = "Asalto II",
		name_tr = "Saldırı II",
		branch = "assault",
		tier = 2,
		star_cost = 4,
		parent_class = "assault",
		desc = "Закаленный ветеран штурма: бронированный клубень с увеличенным арсеналом.",
		desc_en = "A battle-hardened assault veteran: an armored tuber with an expanded arsenal.",
		desc_pt = "Veterano de assalto calejado: um tubérculo blindado com arsenal ampliado.",
		desc_fr = "Un vétéran de l'assaut endurci : un tubercule blindé à l'arsenal étoffé.",
		desc_es = "Un veterano de asalto curtido: un tubérculo blindado con arsenal ampliado.",
		desc_tr = "Savaşta pişmiş saldırı gazisi: cephaneliği genişletilmiş zırhlı yumru.",
		stats = {
			base_hp = 130,
			max_hp = 130,
			mass = 1.15,
			walk_speed_mult = 1.08,
			jump_mult = 1.05,
		},
		base_arsenal = {
			grenade = -1,
			burst = 6,
			shotgun = 5,
			knife = 4,
			molotov = 2,
		},
		active_skill = {
			id = "tactical_breach",
			name = "Тактический прорыв",
			name_en = "Tactical Breach",
			name_pt = "Rompimento Tático",
			name_fr = "Percée Tactique",
			name_es = "Brecha Táctica",
			name_tr = "Taktik Hamle",
			desc = "Щит: -50% урона до следующего хода команды и рывок вперёд",
			desc_en = "Shield: -50% damage until your team's next turn, plus a dash forward",
			desc_pt = "Escudo: -50% de dano até o próximo turno da equipe e uma investida à frente",
			desc_fr = "Bouclier : -50 % de dégâts jusqu'au prochain tour de l'équipe et une ruée en avant",
			desc_es = "Escudo: -50 % de daño hasta el próximo turno del equipo y una embestida",
			desc_tr = "Kalkan: takımın sonraki turuna dek %50 az hasar ve ileri atılış",
			cooldown_turns = 3,
			icon = "crosshair",
			effect_type = "buff",
		},
	},

	sniper = {
		id = "sniper",
		name = "Снайпер",
		name_en = "Sniper",
		name_pt = "Atirador",
		name_fr = "Sniper",
		name_es = "Francotirador",
		name_tr = "Keskin Nişancı",
		branch = "assault",
		tier = 2,
		star_cost = 4,
		parent_class = "assault",
		desc = "Точный стрелок со шпажкой-снайпером. Легкий клубень для дальних дистанций.",
		desc_en = "A precise marksman with a sniper skewer. A light tuber for long range.",
		desc_pt = "Atirador preciso com espeto de precisão. Um tubérculo leve para longas distâncias.",
		desc_fr = "Un tireur précis armé d'une brochette sniper. Un tubercule léger pour les longues distances.",
		desc_es = "Un tirador preciso con brocheta francotiradora. Un tubérculo ligero para largas distancias.",
		desc_tr = "Şiş tüfeğiyle isabetli bir nişancı. Uzun mesafeler için hafif bir yumru.",
		stats = {
			base_hp = 90,
			max_hp = 90,
			mass = 0.85,
			walk_speed_mult = 1.0,
			jump_mult = 1.0,
		},
		base_arsenal = {
			grenade = -1,
			rifle = 5,
			knife = 3,
		},
		active_skill = {
			id = "eagle_eye",
			name = "Орлиный глаз",
			name_en = "Eagle Eye",
			name_pt = "Olho de Águia",
			name_fr = "Œil d'Aigle",
			name_es = "Ojo de Águila",
			name_tr = "Kartal Gözü",
			desc = "В этот ход выстрел не замечает ветра и наносит +30% урона",
			desc_en = "This turn your shot ignores wind and deals +30% damage",
			desc_pt = "Neste turno o tiro ignora o vento e causa +30% de dano",
			desc_fr = "Ce tour, le tir ignore le vent et inflige +30 % de dégâts",
			desc_es = "Este turno el disparo ignora el viento y hace un 30 % más de daño",
			desc_tr = "Bu tur atış rüzgârı yok sayar ve %30 fazla hasar verir",
			cooldown_turns = 2,
			icon = "skewer_dart",
			effect_type = "buff",
		},
	},

	-- Ветвь 2: САПЕР
	sapper = {
		id = "sapper",
		name = "Сапер",
		name_en = "Sapper",
		name_pt = "Sapador",
		name_fr = "Sapeur",
		name_es = "Zapador",
		name_tr = "Istihkâmcı",
		branch = "sapper",
		tier = 1,
		star_cost = 2,
		parent_class = "recruit",
		desc = "Специалист по пробитию грунта, бурению укреплений и созданию укрытий.",
		desc_en = "A specialist in breaching soil, drilling through fortifications and building cover.",
		desc_pt = "Especialista em perfurar o solo, furar fortificações e criar abrigos.",
		desc_fr = "Spécialiste du percement de terrain, du forage de fortifications et de la création d'abris.",
		desc_es = "Especialista en perforar el terreno, taladrar fortificaciones y crear refugios.",
		desc_tr = "Toprağı delme, tahkimatları sondajlama ve siper kurma uzmanı.",
		stats = {
			base_hp = 120,
			max_hp = 120,
			mass = 1.25,
			walk_speed_mult = 0.95,
			jump_mult = 0.95,
		},
		base_arsenal = {
			grenade = -1,
			drill = 4,
			garlic = 2,
			shotgun = 2,
			dynamite = 1,
		},
		active_skill = {
			id = "trench_dig",
			name = "Окоп",
			name_en = "Trench Fortify",
			name_pt = "Fortificar Trincheira",
			name_fr = "Tranchée Fortifiée",
			name_es = "Trinchera Fortificada",
			name_tr = "Siper Takviyesi",
			desc = "Окапывается на месте: -35% урона до следующего хода команды",
			desc_en = "Digs a trench underfoot: -35% damage until your team's next turn",
			desc_pt = "Cava uma trincheira: -35% de dano até o próximo turno da equipe",
			desc_fr = "Creuse une tranchée : -35 % de dégâts jusqu'au prochain tour de l'équipe",
			desc_es = "Cava una trinchera: -35 % de daño hasta el próximo turno del equipo",
			desc_tr = "Siper kazar: takımın sonraki turuna dek %35 az hasar",
			cooldown_turns = 3,
			icon = "drill_missile",
			effect_type = "buff",
		},
	},

	sapper_2 = {
		id = "sapper_2",
		name = "Сапер II",
		name_en = "Sapper II",
		name_pt = "Sapador II",
		name_fr = "Sapeur II",
		name_es = "Zapador II",
		name_tr = "Istihkâmcı II",
		branch = "sapper",
		tier = 2,
		star_cost = 4,
		parent_class = "sapper",
		desc = "Мастер подрывных работ и тяжелого бурения. Высокая масса и устойчивость.",
		desc_en = "A master of demolition and heavy drilling. High mass and sturdiness.",
		desc_pt = "Mestre em demolição e perfuração pesada. Grande massa e resistência.",
		desc_fr = "Maître des travaux de démolition et du forage lourd. Grande masse et robustesse.",
		desc_es = "Maestro de la demolición y la perforación pesada. Gran masa y resistencia.",
		desc_tr = "Yıkım ve ağır sondaj ustası. Yüksek kütle ve dayanıklılık.",
		stats = {
			base_hp = 140,
			max_hp = 140,
			mass = 1.35,
			walk_speed_mult = 0.95,
			jump_mult = 0.95,
		},
		base_arsenal = {
			grenade = -1,
			drill = 6,
			garlic = 4,
			beetle = 2,
			bazooka = 2,
			cluster = 2,
		},
		active_skill = {
			id = "cluster_trap",
			name = "Минная ловушка",
			name_en = "Mine Trap",
			name_pt = "Armadilha de Mina",
			name_fr = "Piège Miné",
			name_es = "Trampa Minada",
			name_tr = "Mayın Tuzağı",
			desc = "Заряд под ногами: взрыв через 3 с или от касания другого бойца. Саперу не вредит",
			desc_en = "A charge at your feet: blows in 3 s or when another potato touches it. It never hurts you",
			desc_pt = "Carga aos pés: explode em 3 s ou ao toque de outra batata. Não fere quem a plantou",
			desc_fr = "Charge aux pieds : explose en 3 s ou au contact d'une autre patate. Sans danger pour le poseur",
			desc_es = "Carga a tus pies: estalla en 3 s o si otra patata la toca. A ti no te daña",
			desc_tr = "Ayağının dibine patlayıcı: 3 sn sonra ya da başka patates değince patlar. Sana zarar vermez",
			cooldown_turns = 3,
			icon = "tnt_barrel",
			effect_type = "offensive",
		},
	},

	commando = {
		id = "commando",
		name = "Командо",
		name_en = "Commando",
		name_pt = "Comando",
		name_fr = "Commando",
		name_es = "Comando",
		name_tr = "Komando",
		branch = "sapper",
		tier = 2,
		star_cost = 4,
		parent_class = "sapper",
		desc = "Диверсант и специалист по скрытным операциям. Высокая подвижность и нож.",
		desc_en = "A saboteur and stealth-ops specialist. High mobility and a knife.",
		desc_pt = "Sabotador e especialista em operações furtivas. Muita mobilidade e uma faca.",
		desc_fr = "Saboteur et spécialiste des opérations discrètes. Très mobile, armé d'un couteau.",
		desc_es = "Saboteador y especialista en operaciones sigilosas. Mucha movilidad y un cuchillo.",
		desc_tr = "Sabotajcı ve gizli operasyon uzmanı. Yüksek hareket kabiliyeti ve bıçak.",
		stats = {
			base_hp = 105,
			max_hp = 105,
			mass = 0.90,
			walk_speed_mult = 1.20,
			jump_mult = 1.15,
		},
		base_arsenal = {
			grenade = -1,
			knife = 6,
			burst = 4,
			molotov = 3,
			garlic = 2,
			dynamite = 1,
		},
		active_skill = {
			id = "smoke_screen",
			name = "Дымовая завеса",
			name_en = "Smoke Screen",
			name_pt = "Cortina de Fumaça",
			name_fr = "Écran de Fumée",
			name_es = "Cortina de Humo",
			name_tr = "Duman Perdesi",
			desc = "Дым и прыжок: снимает негативные эффекты, -25% урона до следующего хода команды",
			desc_en = "Smoke and a leap: clears bad effects, -25% damage until your team's next turn",
			desc_pt = "Fumaça e salto: remove efeitos ruins, -25% de dano até o próximo turno da equipe",
			desc_fr = "Fumée et saut : retire les effets néfastes, -25 % de dégâts jusqu'au prochain tour",
			desc_es = "Humo y salto: quita efectos negativos, -25 % de daño hasta el próximo turno del equipo",
			desc_tr = "Duman ve sıçrayış: kötü etkileri siler, takımın sonraki turuna dek %25 az hasar",
			cooldown_turns = 3,
			icon = "smoke",
			effect_type = "cleanse",
		},
	},

	-- Ветвь 3: АРТИЛЛЕРИСТ
	artillery = {
		id = "artillery",
		name = "Артиллерист",
		name_en = "Artillery",
		name_pt = "Artilharia",
		name_fr = "Artillerie",
		name_es = "Artillería",
		name_tr = "Topçu",
		branch = "artillery",
		tier = 1,
		star_cost = 2,
		parent_class = "recruit",
		desc = "Специалист по навесной стрельбе и тяжелым взрывам из толкушки-базуки.",
		desc_en = "A specialist in lobbed fire and heavy blasts from the masher-bazooka.",
		desc_pt = "Especialista em tiro parabólico e grandes explosões com o amassador-bazuca.",
		desc_fr = "Spécialiste du tir en cloche et des grosses explosions avec le pilon-bazooka.",
		desc_es = "Especialista en tiro curvo y grandes explosiones con el machacador-bazuca.",
		desc_tr = "Havan atışı ve ezici-bazukayla ağır patlamalar uzmanı.",
		stats = {
			base_hp = 110,
			max_hp = 110,
			mass = 1.30,
			walk_speed_mult = 0.90,
			jump_mult = 0.90,
		},
		base_arsenal = {
			grenade = -1,
			bazooka = 4,
			garlic = 2,
			homing = 1,
		},
		active_skill = {
			id = "siege_stance",
			name = "Осадный режим",
			name_en = "Siege Stance",
			name_pt = "Modo de Cerco",
			name_fr = "Mode Siège",
			name_es = "Modo Asedio",
			name_tr = "Kuşatma Duruşu",
			desc = "Выстрел этого хода: +35% силы и радиуса взрыва, +15% урона",
			desc_en = "This turn's shot: +35% power and blast radius, +15% damage",
			desc_pt = "Tiro deste turno: +35% de força e raio de explosão, +15% de dano",
			desc_fr = "Tir de ce tour : +35 % de puissance et de rayon d'explosion, +15 % de dégâts",
			desc_es = "Disparo de este turno: +35 % de potencia y radio de explosión, +15 % de daño",
			desc_tr = "Bu turun atışı: %35 fazla güç ve patlama yarıçapı, %15 fazla hasar",
			cooldown_turns = 3,
			icon = "masher_bazooka",
			effect_type = "buff",
		},
	},

	artillery_2 = {
		id = "artillery_2",
		name = "Артиллерист II",
		name_en = "Artillery II",
		name_pt = "Artilharia II",
		name_fr = "Artillerie II",
		name_es = "Artillería II",
		name_tr = "Topçu II",
		branch = "artillery",
		tier = 2,
		star_cost = 4,
		parent_class = "artillery",
		desc = "Тяжелая осадная батарея: колоссальная разрушительная сила и воронки.",
		desc_en = "A heavy siege battery: colossal destructive power and craters.",
		desc_pt = "Bateria de cerco pesada: poder destrutivo colossal e crateras.",
		desc_fr = "Une lourde batterie de siège : puissance destructrice colossale et cratères.",
		desc_es = "Una pesada batería de asedio: poder destructivo colosal y cráteres.",
		desc_tr = "Ağır kuşatma bataryası: devasa yıkım gücü ve kraterler.",
		stats = {
			base_hp = 125,
			max_hp = 125,
			mass = 1.40,
			walk_speed_mult = 0.85,
			jump_mult = 0.85,
		},
		base_arsenal = {
			grenade = -1,
			bazooka = 6,
			airstrike = 1,
			holy_grenade = 1,
		},
		active_skill = {
			id = "carpet_salvo",
			name = "Артналет",
			name_en = "Artillery Salvo",
			name_pt = "Salva de Artilharia",
			name_fr = "Salve d'Artillerie",
			name_es = "Salva de Artillería",
			name_tr = "Topçu Yaylımı",
			desc = "Вслед за выстрелом этого хода в ту же точку падает авиабомба",
			desc_en = "An air bomb follows this turn's shot and strikes the same spot",
			desc_pt = "Uma bomba aérea segue o tiro deste turno e atinge o mesmo ponto",
			desc_fr = "Une bombe aérienne suit le tir de ce tour et frappe le même endroit",
			desc_es = "Una bomba aérea sigue al disparo de este turno y cae en el mismo punto",
			desc_tr = "Bu turun atışının ardından aynı noktaya hava bombası düşer",
			cooldown_turns = 4,
			icon = "air_bomb",
			effect_type = "offensive",
		},
	},

	rocketeer = {
		id = "rocketeer",
		name = "Ракетчик",
		name_en = "Rocketeer",
		name_pt = "Foguetista",
		name_fr = "Fuséen",
		name_es = "Cohetero",
		name_tr = "Roketçi",
		branch = "artillery",
		tier = 2,
		star_cost = 4,
		parent_class = "artillery",
		desc = "Мобильный стрелок реактивными снарядами, преодолевающий любые высоты.",
		desc_en = "A mobile rocket shooter who clears any height.",
		desc_pt = "Atirador móvel de foguetes que supera qualquer altura.",
		desc_fr = "Un tireur de roquettes mobile qui franchit toutes les hauteurs.",
		desc_es = "Un tirador de cohetes móvil que supera cualquier altura.",
		desc_tr = "Her yüksekliği aşan, hareketli bir roket atıcı.",
		stats = {
			base_hp = 95,
			max_hp = 95,
			mass = 0.80,
			walk_speed_mult = 1.10,
			jump_mult = 1.25,
		},
		base_arsenal = {
			grenade = -1,
			bazooka = 5,
			homing = 2,
			drill = 3,
			burst = 2,
		},
		active_skill = {
			id = "rocket_jump",
			name = "Ракетный прыжок",
			name_en = "Rocket Jump",
			name_pt = "Salto-Foguete",
			name_fr = "Saut à la Roquette",
			name_es = "Salto Cohete",
			name_tr = "Roket Zıplaması",
			desc = "Высокий реактивный прыжок туда, куда смотрит боец: через горы и стены",
			desc_en = "A high rocket jump the way you face, over hills and walls",
			desc_pt = "Um alto salto-foguete para onde o lutador olha, por cima de montes e muros",
			desc_fr = "Un grand saut à la roquette droit devant, par-dessus collines et murs",
			desc_es = "Un gran salto cohete hacia donde miras, por encima de colinas y muros",
			desc_tr = "Baktığın yöne yüksek roket zıplaması: tepelerin ve duvarların üzerinden",
			cooldown_turns = 2,
			icon = "spark",
			effect_type = "mobility",
		},
	},

	-- Ветвь 4: МЕДИК
	medic = {
		id = "medic",
		name = "Медик",
		name_en = "Medic",
		name_pt = "Médico",
		name_fr = "Médic",
		name_es = "Médico",
		name_tr = "Sağlıkçı",
		branch = "medic",
		tier = 1,
		star_cost = 2,
		parent_class = "recruit",
		desc = "Полевой санитар: лечит союзников, очищает дебаффы и травит врагов перцем.",
		desc_en = "A field medic: heals allies, cleanses debuffs and poisons enemies with pepper.",
		desc_pt = "Paramédico de campo: cura aliados, remove debuffs e envenena inimigos com pimenta.",
		desc_fr = "Infirmier de terrain : soigne ses alliés, purge les débuffs et empoisonne les ennemis au piment.",
		desc_es = "Sanitario de campo: cura aliados, limpia debuffs y envenena enemigos con pimienta.",
		desc_tr = "Sahra sağlıkçısı: müttefikleri iyileştirir, zayıflatmaları temizler, düşmanları biberle zehirler.",
		stats = {
			base_hp = 105,
			max_hp = 105,
			mass = 1.0,
			walk_speed_mult = 1.05,
			jump_mult = 1.0,
		},
		base_arsenal = {
			grenade = -1,
			pepper = 4,
			molotov = 2,
			shotgun = 2,
		},
		active_skill = {
			id = "first_aid",
			name = "Полевая аптечка",
			name_en = "Field Aid",
			name_pt = "Primeiros Socorros",
			name_fr = "Soins de Terrain",
			name_es = "Primeros Auxilios",
			name_tr = "Sahra Müdahalesi",
			desc = "+25 HP самому раненому союзнику (или себе), снимает горение и яд",
			desc_en = "+25 HP to the most wounded ally (or yourself) and cures burning and poison",
			desc_pt = "+25 HP ao aliado mais ferido (ou a si) e cura queimadura e veneno",
			desc_fr = "+25 PV à l'allié le plus blessé (ou à soi) ; soigne brûlure et poison",
			desc_es = "+25 HP al aliado más herido (o a ti) y cura quemadura y veneno",
			desc_tr = "En yaralı dosta (ya da kendine) +25 HP; yanma ve zehri geçirir",
			cooldown_turns = 3,
			icon = "ic_heart",
			icon_texture = "ui",
			effect_type = "heal",
		},
	},

	surgeon = {
		id = "surgeon",
		name = "Хирург",
		name_en = "Surgeon",
		name_pt = "Cirurgião",
		name_fr = "Chirurgien",
		name_es = "Cirujano",
		name_tr = "Cerrah",
		branch = "medic",
		tier = 2,
		star_cost = 4,
		parent_class = "medic",
		desc = "Главврач картофельного госпиталя: мощное лечение, святая реанимация и биогель.",
		desc_en = "Chief physician of the potato hospital: powerful healing, holy resuscitation and biogel.",
		desc_pt = "Médico-chefe do hospital das batatas: cura poderosa, reanimação santa e biogel.",
		desc_fr = "Médecin-chef de l'hôpital des patates : soins puissants, réanimation sacrée et biogel.",
		desc_es = "Médico jefe del hospital patatero: curación poderosa, reanimación santa y biogel.",
		desc_tr = "Patates hastanesinin başhekimi: güçlü iyileştirme, kutsal canlandırma ve biyojel.",
		stats = {
			base_hp = 120,
			max_hp = 120,
			mass = 1.05,
			walk_speed_mult = 1.05,
			jump_mult = 1.0,
		},
		base_arsenal = {
			grenade = -1,
			pepper = 6,
			holy_grenade = 1,
			knife = 4,
			molotov = 3,
		},
		active_skill = {
			id = "biogel_surge",
			name = "Биогель / Реанимация",
			name_en = "Biogel Surge",
			name_pt = "Surto de Biogel",
			name_fr = "Poussée de Biogel",
			name_es = "Oleada de Biogel",
			name_tr = "Biyojel Dalgası",
			desc = "Самому раненому: +25 HP, снимает все эффекты и даёт +8 HP в начале 2 его ходов",
			desc_en = "Most wounded ally: +25 HP, all bad effects gone, +8 HP on their next 2 turns",
			desc_pt = "Aliado mais ferido: +25 HP, sem efeitos ruins, +8 HP nos 2 próximos turnos dele",
			desc_fr = "Allié le plus blessé : +25 PV, plus d'effets néfastes, +8 PV à ses 2 prochains tours",
			desc_es = "Al más herido: +25 HP, sin efectos negativos y +8 HP en sus 2 próximos turnos",
			desc_tr = "En yaralı dosta +25 HP, kötü etkiler silinir, sonraki 2 turunda +8 HP",
			cooldown_turns = 4,
			icon = "holy_spud",
			effect_type = "heal",
		},
	},

	-- Ветвь 5: ТАНК
	tank = {
		id = "tank",
		name = "Танк",
		name_en = "Tank",
		name_pt = "Tanque",
		name_fr = "Char",
		name_es = "Tanque",
		name_tr = "Tank",
		branch = "tank",
		tier = 1,
		star_cost = 2,
		parent_class = "recruit",
		desc = "Тяжелобронированный рыцарь-клубень со щитом и боевым топором. Несгибаемая стойкость.",
		desc_en = "A heavily armored knight-tuber with a shield and battle axe. Unbending resilience.",
		desc_pt = "Cavaleiro-tubérculo fortemente blindado com escudo e machado de batalha. Resistência inabalável.",
		desc_fr = "Un chevalier-tubercule lourdement blindé, avec bouclier et hache de guerre. Une endurance inflexible.",
		desc_es = "Un caballero-tubérculo muy blindado con escudo y hacha de combate. Resistencia inquebrantable.",
		desc_tr = "Kalkanlı ve savaş baltalı, ağır zırhlı şövalye yumru. Eğilmez dayanıklılık.",
		stats = {
			base_hp = 150,
			max_hp = 150,
			mass = 1.60,
			walk_speed_mult = 0.85,
			jump_mult = 0.80,
		},
		base_arsenal = {
			grenade = -1,
			knife = 5,
			shotgun = 3,
			bazooka = 2,
		},
		active_skill = {
			id = "iron_bastion",
			name = "Стальной бастион",
			name_en = "Iron Bastion",
			name_pt = "Bastião de Ferro",
			name_fr = "Bastion de Fer",
			name_es = "Bastión de Hierro",
			name_tr = "Demir Kale",
			desc = "Щит: -40% урона и никакого отбрасывания до следующего хода команды",
			desc_en = "Shield: -40% damage and no knockback until your team's next turn",
			desc_pt = "Escudo: -40% de dano e sem repulsão até o próximo turno da equipe",
			desc_fr = "Bouclier : -40 % de dégâts et aucun recul jusqu'au prochain tour de l'équipe",
			desc_es = "Escudo: -40 % de daño y sin retroceso hasta el próximo turno del equipo",
			desc_tr = "Kalkan: takımın sonraki turuna dek %40 az hasar ve savrulma yok",
			cooldown_turns = 3,
			icon = "knife",
			effect_type = "buff",
		},
	},
}

-- Potato body art of each class (atlas images in main/assets/game.atlas)
M.SPRITES = {
	recruit = "recruit",
	assault = "assault",
	assault_2 = "assault",
	sniper = "sniper",
	sapper = "sapper",
	sapper_2 = "sapper",
	commando = "sapper",
	artillery = "tank",
	artillery_2 = "tank",
	rocketeer = "tank",
	medic = "medic",
	surgeon = "medic",
	engineer = "sapper",
	tank = "tank",
}

function M.sprite_of(class_id)
	return M.SPRITES[class_id] or "recruit"
end

-- Fast lookup / query helpers
function M.get(class_id)
	return M.CLASSES[class_id] or M.CLASSES[M.DEFAULT_CLASS_ID]
end

function M.get_default()
	return M.CLASSES[M.DEFAULT_CLASS_ID]
end

function M.get_star_cost(class_id)
	local c = M.get(class_id)
	return (c and c.star_cost) or 0
end

-- Pool of specialized classes (excluding 'recruit') for quick match / skirmish randomization
M.NON_RECRUIT_CLASS_IDS = {
	"assault", "assault_2", "sniper",
	"sapper", "sapper_2", "commando",
	"artillery", "artillery_2", "rocketeer",
	"medic", "surgeon", "tank"
}

function M.get_random_specialized_class()
	return M.NON_RECRUIT_CLASS_IDS[math.random(1, #M.NON_RECRUIT_CLASS_IDS)]
end

function M.list()
	local result = {}
	for _, c in pairs(M.CLASSES) do
		table.insert(result, c)
	end
	table.sort(result, function(a, b)
		if a.tier ~= b.tier then
			return a.tier < b.tier
		end
		return a.id < b.id
	end)
	return result
end

function M.get_by_branch(branch)
	local result = {}
	for _, c in pairs(M.CLASSES) do
		if c.branch == branch then
			table.insert(result, c)
		end
	end
	return result
end

function M.get_promotions(class_id)
	local result = {}
	for _, c in pairs(M.CLASSES) do
		if c.parent_class == class_id then
			table.insert(result, c)
		end
	end
	return result
end

local CLASS_TRANSLATIONS = {
	recruit     = { ru = "Новобранец",   en = "Recruit",      tr = "Acemi",         es = "Recluta",        pt = "Recruta",        fr = "Recrue" },
	assault     = { ru = "Штурмовик",    en = "Assault",      tr = "Saldırı Eri",   es = "Asalto",         pt = "Assalto",        fr = "Assaut" },
	assault_2   = { ru = "Штурмовик II", en = "Assault II",   tr = "Saldırı Eri II",es = "Asalto II",      pt = "Assalto II",     fr = "Assaut II" },
	sniper      = { ru = "Снайпер",      en = "Sniper",       tr = "Keskin Nişancı",es = "Francotirador",  pt = "Franco-Atirador",fr = "Tireur d'Élite" },
	sapper      = { ru = "Сапер",        en = "Sapper",       tr = "İstihkâmcı",    es = "Zapador",        pt = "Sapeador",       fr = "Sapeur" },
	sapper_2    = { ru = "Сапер II",     en = "Sapper II",    tr = "İstihkâmcı II", es = "Zapador II",     pt = "Sapeador II",    fr = "Sapeur II" },
	commando    = { ru = "Командо",      en = "Commando",     tr = "Komando",       es = "Comando",        pt = "Comando",        fr = "Commando" },
	artillery   = { ru = "Артиллерист",  en = "Artillery",    tr = "Topçu",         es = "Artillero",      pt = "Artilheiro",     fr = "Artilleur" },
	artillery_2 = { ru = "Артиллерист II",en = "Artillery II",tr = "Topçu II",     es = "Artillero II",   pt = "Artilheiro II",  fr = "Artilleur II" },
	rocketeer   = { ru = "Ракетчик",     en = "Rocketeer",    tr = "Roketçi",       es = "Cohetero",       pt = "Fogueteiro",     fr = "Roquetier" },
	medic       = { ru = "Медик",        en = "Medic",        tr = "Sıhhiyeci",     es = "Médico",         pt = "Médico",         fr = "Médecin" },
	surgeon     = { ru = "Хирург",       en = "Surgeon",      tr = "Cerrah",        es = "Cirujano",       pt = "Cirurgião",      fr = "Chirurgien" },
	tank        = { ru = "Танк",         en = "Tank",         tr = "Tankçı",        es = "Tanque",         pt = "Tanque",         fr = "Blindé" },
}

function M.get_class_name(class_id, lang)
	lang = lang or "en"
	local entry = CLASS_TRANSLATIONS[class_id]
	if entry then
		return entry[lang] or entry.en or class_id
	end
	local c = M.CLASSES[class_id]
	if c then
		return (lang == "ru" and c.name) or c.name_en or c.name or class_id
	end
	return class_id
end

-- Extensible registration API: allows registering new custom archetypes at runtime
function M.register(class_def)
	if not class_def or not class_def.id then
		return false
	end
	class_def.stats = class_def.stats or { base_hp = 100, max_hp = 100, mass = 1.0, walk_speed_mult = 1.0, jump_mult = 1.0 }
	class_def.base_arsenal = class_def.base_arsenal or { grenade = -1 }
	M.CLASSES[class_def.id] = class_def
	return true
end

return M
