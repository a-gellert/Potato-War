-- lua_modules/strings.lua
-- Texts of the midcore interface (menu, arsenal, squad, results, map), all six languages side by
-- side. lua_modules/i18n.lua merges them into its dictionaries, so they are read with i18n.t(key).

return {
	-- main menu
	ui_campaign = { ru = "КАРТА ВОЙНЫ", en = "WAR MAP", pt = "MAPA DE GUERRA", fr = "CARTE DE GUERRE", es = "MAPA DE GUERRA", tr = "SAVAŞ HARİTASI" },
	ui_quick = { ru = "БЫСТРЫЙ БОЙ", en = "QUICK BATTLE", pt = "BATALHA RÁPIDA", fr = "COMBAT RAPIDE", es = "BATALLA RÁPIDA", tr = "HIZLI SAVAŞ" },
	ui_arsenal = { ru = "АРСЕНАЛ", en = "ARSENAL", pt = "ARSENAL", fr = "ARSENAL", es = "ARSENAL", tr = "CEPHANELİK" },
	ui_squad = { ru = "ОТРЯД", en = "SQUAD", pt = "ESQUADRÃO", fr = "ESCOUADE", es = "ESCUADRÓN", tr = "TİM" },
	ui_hats = { ru = "ШАПКИ", en = "HATS", pt = "CHAPÉUS", fr = "CHAPEAUX", es = "SOMBREROS", tr = "ŞAPKALAR" },
	ui_settings = { ru = "НАСТРОЙКИ", en = "SETTINGS", pt = "OPÇÕES", fr = "OPTIONS", es = "AJUSTES", tr = "AYARLAR" },
	ui_upgrades = { ru = "УЛУЧШЕНИЯ", en = "UPGRADES", pt = "MELHORIAS", fr = "AMÉLIORATIONS", es = "MEJORAS", tr = "GELİŞTİRMELER" },
	ui_upgrades_hint = { ru = "Постоянные бонусы, действующие во всех боях", en = "Permanent bonuses that apply in every battle", pt = "Bônus permanentes válidos em todas as batalhas", fr = "Bonus permanents valables dans tous les combats", es = "Bonificaciones permanentes válidas en todas las batallas", tr = "Her savaşta geçerli kalıcı bonuslar" },

	-- aiming meter / tutorial hint
	aim_title = { ru = "АТАКА", en = "ATTACK", pt = "ATAQUE", fr = "ATTAQUE", es = "ATAQUE", tr = "SALDIRI" },
	aim_power = { ru = "СИЛА ВЫСТРЕЛА", en = "SHOT POWER", pt = "FORÇA DO TIRO", fr = "PUISSANCE DU TIR", es = "FUERZA DEL TIRO", tr = "ATIŞ GÜCÜ" },
	aim_angle = { ru = "УГОЛ", en = "ANGLE", pt = "ÂNGULO", fr = "ANGLE", es = "ÁNGULO", tr = "AÇI" },
	aim_target = { ru = "ЦЕЛЬ!", en = "ON TARGET!", pt = "NO ALVO!", fr = "CIBLE !", es = "¡EN EL BLANCO!", tr = "HEDEFTE!" },
	aim_target_hint = { ru = "Враг в зоне взрыва", en = "Enemy inside the blast", pt = "Inimigo na área da explosão", fr = "Ennemi dans la zone d'explosion", es = "Enemigo dentro de la explosión", tr = "Düşman patlama alanında" },
	aim_danger = { ru = "РИСК!", en = "DANGER!", pt = "PERIGO!", fr = "DANGER !", es = "¡PELIGRO!", tr = "TEHLİKE!" },
	aim_danger_hint = { ru = "Вы в зоне взрыва", en = "You are inside the blast", pt = "Você está na área da explosão", fr = "Vous êtes dans la zone d'explosion", es = "Estás dentro de la explosión", tr = "Patlama alanındasınız" },

	-- turn banner
	turn_your = { ru = "ВАШ ХОД", en = "YOUR TURN", pt = "SEU TURNO", fr = "À VOUS !", es = "TU TURNO", tr = "SENİN SIRAN" },
	turn_enemy = { ru = "ХОД ВРАГА", en = "ENEMY TURN", pt = "TURNO INIMIGO", fr = "TOUR ENNEMI", es = "TURNO ENEMIGO", tr = "DÜŞMAN SIRASI" },
	turn_fight = { ru = "В БОЙ!", en = "FIGHT!", pt = "LUTAR!", fr = "AU COMBAT !", es = "¡A LUCHAR!", tr = "SAVAŞ!" },
	turn_fight_sub = { ru = "Уничтожь команду противника", en = "Destroy the enemy squad", pt = "Destrua o esquadrão inimigo", fr = "Détruisez l'escadron ennemi", es = "Destruye al escuadrón enemigo", tr = "Düşman timini yok et" },
	ui_commander = { ru = "КОМАНДИР", en = "COMMANDER", pt = "COMANDANTE", fr = "COMMANDANT", es = "COMANDANTE", tr = "KOMUTAN" },
	ui_campaign_card = { ru = "КАМПАНИЯ", en = "CAMPAIGN", pt = "CAMPANHA", fr = "CAMPAGNE", es = "CAMPAÑA", tr = "SEFER" },
	ui_sectors_fmt = { ru = "Секторы: %d/%d", en = "Sectors: %d/%d", pt = "Setores: %d/%d", fr = "Secteurs : %d/%d", es = "Sectores: %d/%d", tr = "Sektörler: %d/%d" },
	ui_turn_fmt = { ru = "Ход %d", en = "Turn %d", pt = "Turno %d", fr = "Tour %d", es = "Turno %d", tr = "Tur %d" },
	ui_subtitle = { ru = "Пошаговая артиллерия", en = "Turn-based artillery", pt = "Artilharia por turnos", fr = "Artillerie au tour par tour", es = "Artillería por turnos", tr = "Sıra tabanlı topçu" },
	ui_fighters_fmt = { ru = "Бойцов в отряде: %d", en = "Fighters in squad: %d", pt = "Lutadores no esquadrão: %d", fr = "Combattants : %d", es = "Combatientes: %d", tr = "Timdeki asker: %d" },

	-- settings
	ui_sounds = { ru = "Звуки", en = "Sounds", pt = "Sons", fr = "Sons", es = "Sonidos", tr = "Sesler" },
	ui_music = { ru = "Музыка", en = "Music", pt = "Música", fr = "Musique", es = "Música", tr = "Müzik" },
	ui_language = { ru = "Язык", en = "Language", pt = "Idioma", fr = "Langue", es = "Idioma", tr = "Dil" },

	-- weapons / ammo
	ammo_inf = { ru = "БЕСК.", en = "INF", pt = "INF", fr = "INF", es = "INF", tr = "SONSUZ" },

	-- in-battle pause & exit dialog
	pause_title = { ru = "ПАУЗА", en = "PAUSE", pt = "PAUSA", fr = "PAUSE", es = "PAUSA", tr = "DURAKLAT" },
	pause_resume = { ru = "ПРОДОЛЖИТЬ", en = "RESUME", pt = "CONTINUAR", fr = "CONTINUER", es = "CONTINUAR", tr = "DEVAM ET" },
	pause_exit = { ru = "ВЫЙТИ В МЕНЮ", en = "EXIT TO MENU", pt = "SAIR PARA O MENU", fr = "QUITTER VERS LE MENU", es = "SALIR AL MENÚ", tr = "MENÜYE DÖN" },
	pause_exit_confirm_title = { ru = "ВЫЙТИ ИЗ БОЯ?", en = "LEAVE BATTLE?", pt = "SAIR DA BATALHA?", fr = "QUITTER LE COMBAT ?", es = "¿ABANDONAR BATALLA?", tr = "SAVAŞTAN ÇIKILSIN MI?" },
	pause_exit_confirm_desc = { ru = "Текущий прогресс боя будет потерян. Вы уверены?", en = "Current battle progress will be lost. Are you sure?", pt = "O progresso da batalha atual será perdido. Tem certeza?", fr = "La progression du combat actuel sera perdue. Êtes-vous sûr ?", es = "El progreso de la batalla actual se perderá. ¿Estás seguro?", tr = "Mevcut savaş ilerlemesi kaybolacak. Emin misiniz?" },
	pause_btn_cancel = { ru = "ОТМЕНА", en = "CANCEL", pt = "CANCELAR", fr = "ANNULER", es = "CANCELAR", tr = "İPTAL" },
	pause_btn_exit = { ru = "ВЫЙТИ", en = "EXIT", pt = "SAIR", fr = "QUITTER", es = "SALIR", tr = "ÇIK" },

	-- common
	ui_back = { ru = "НАЗАД", en = "BACK", pt = "VOLTAR", fr = "RETOUR", es = "VOLVER", tr = "GERİ" },
	ui_close = { ru = "ЗАКРЫТЬ", en = "CLOSE", pt = "FECHAR", fr = "FERMER", es = "CERRAR", tr = "KAPAT" },
	ui_coins = { ru = "Монеты", en = "Coins", pt = "Moedas", fr = "Pièces", es = "Monedas", tr = "Altın" },
	ui_stars = { ru = "Звёзды", en = "Stars", pt = "Estrelas", fr = "Étoiles", es = "Estrellas", tr = "Yıldızlar" },
	ui_need_coins = { ru = "Недостаточно монет", en = "Not enough coins", pt = "Moedas insuficientes", fr = "Pas assez de pièces", es = "Monedas insuficientes", tr = "Yeterli altın yok" },
	ui_need_stars = { ru = "Недостаточно звёзд", en = "Not enough stars", pt = "Estrelas insuficientes", fr = "Pas assez d'étoiles", es = "Estrellas insuficientes", tr = "Yeterli yıldız yok" },

	-- hats
	ui_equip = { ru = "НАДЕТЬ", en = "EQUIP", pt = "EQUIPAR", fr = "ÉQUIPER", es = "EQUIPAR", tr = "KUŞAN" },
	ui_equipped = { ru = "НАДЕТО", en = "EQUIPPED", pt = "EQUIPADO", fr = "ÉQUIPÉ", es = "EQUIPADO", tr = "KUŞANILDI" },

	-- quick battle lobby
	ui_lobby_title = { ru = "БЫСТРЫЙ БОЙ", en = "QUICK BATTLE", pt = "BATALHA RÁPIDA", fr = "COMBAT RAPIDE", es = "BATALLA RÁPIDA", tr = "HIZLI SAVAŞ" },
	ui_lobby_count = { ru = "Бойцов в команде", en = "Fighters per team", pt = "Lutadores por time", fr = "Combattants par équipe", es = "Combatientes por equipo", tr = "Takım başına savaşçı" },
	ui_lobby_opponent = { ru = "Противник", en = "Opponent", pt = "Oponente", fr = "Adversaire", es = "Rival", tr = "Rakip" },
	ui_lobby_bot = { ru = "БОТ", en = "BOT", pt = "BOT", fr = "BOT", es = "BOT", tr = "BOT" },
	ui_lobby_friend = { ru = "ДРУГ", en = "FRIEND", pt = "AMIGO", fr = "AMI", es = "AMIGO", tr = "ARKADAŞ" },
	ui_lobby_blue_hat = { ru = "Шапка синих", en = "Blue team hat", pt = "Chapéu azul", fr = "Chapeau des bleus", es = "Sombrero azul", tr = "Mavi takım şapkası" },
	ui_lobby_red_hat = { ru = "Шапка красных", en = "Red team hat", pt = "Chapéu vermelho", fr = "Chapeau des rouges", es = "Sombrero rojo", tr = "Kırmızı takım şapkası" },
	ui_lobby_biome = { ru = "Местность", en = "Location", pt = "Local", fr = "Lieu", es = "Lugar", tr = "Bölge" },
	ui_lobby_relief = { ru = "Рельеф", en = "Terrain", pt = "Relevo", fr = "Relief", es = "Relieve", tr = "Arazi" },
	ui_lobby_start = { ru = "В БОЙ!", en = "FIGHT!", pt = "LUTAR!", fr = "AU COMBAT !", es = "¡A LUCHAR!", tr = "SAVAŞ!" },
	ui_lobby_hint = { ru = "Победы над ботом приносят опыт отряду и ящики снабжения", en = "Wins against the bot give squad XP and supply crates", pt = "Vitórias contra o bot dão XP ao esquadrão e caixas de suprimentos", fr = "Les victoires contre le bot rapportent de l'XP et des caisses", es = "Las victorias contra el bot dan XP al escuadrón y cajas de suministros", tr = "Bota karşı zaferler tim deneyimi ve ikmal sandığı kazandırır" },
	ui_random = { ru = "Случайно", en = "Random", pt = "Aleatório", fr = "Aléatoire", es = "Aleatorio", tr = "Rastgele" },

	-- arsenal
	ui_level_fmt = { ru = "УР. %d", en = "LV. %d", pt = "NV. %d", fr = "NIV. %d", es = "NV. %d", tr = "SV. %d" },
	ui_max = { ru = "МАКС", en = "MAX", pt = "MÁX", fr = "MAX", es = "MÁX", tr = "MAKS" },
	ui_upgrade = { ru = "УЛУЧШИТЬ", en = "UPGRADE", pt = "MELHORAR", fr = "AMÉLIORER", es = "MEJORAR", tr = "GELİŞTİR" },
	ui_damage = { ru = "Урон", en = "Damage", pt = "Dano", fr = "Dégâts", es = "Daño", tr = "Hasar" },
	ui_radius = { ru = "Радиус взрыва", en = "Blast radius", pt = "Raio da explosão", fr = "Rayon d'explosion", es = "Radio de explosión", tr = "Patlama yarıçapı" },
	ui_bonus_ammo = { ru = "Доп. заряды", en = "Extra ammo", pt = "Munição extra", fr = "Munitions bonus", es = "Munición extra", tr = "Ek cephane" },
	ui_blueprints = { ru = "Чертежи", en = "Blueprints", pt = "Projetos", fr = "Plans", es = "Planos", tr = "Planlar" },
	ui_need_blueprints = { ru = "Чертежи выпадают из ящиков снабжения", en = "Blueprints come from supply crates", pt = "Projetos vêm das caixas de suprimentos", fr = "Les plans viennent des caisses de ravitaillement", es = "Los planos salen de las cajas de suministros", tr = "Planlar ikmal sandıklarından çıkar" },
	ui_arsenal_hint = { ru = "Улучшения действуют во всех боях против ботов", en = "Upgrades work in every battle against bots", pt = "As melhorias valem em toda batalha contra bots", fr = "Les améliorations comptent dans chaque combat contre les bots", es = "Las mejoras valen en cada batalla contra bots", tr = "Geliştirmeler botlara karşı her savaşta geçerli" },
	ui_carried_by = { ru = "Носят: %s", en = "Carried by: %s", pt = "Usada por: %s", fr = "Portée par : %s", es = "La llevan: %s", tr = "Taşıyanlar: %s" },
	ui_from_airdrops = { ru = "Попадается в ящиках, которые сбрасывают в бою", en = "Found in crates dropped during battle", pt = "Vem nas caixas lançadas durante a batalha", fr = "Dans les caisses parachutées pendant le combat", es = "Aparece en cajas lanzadas durante la batalla", tr = "Savaşta atılan sandıklardan çıkar" },
	ui_max_level = { ru = "Максимальный уровень", en = "Maximum level", pt = "Nível máximo", fr = "Niveau maximum", es = "Nivel máximo", tr = "Azami seviye" },
	rarity_common = { ru = "ОБЫЧНОЕ", en = "COMMON", pt = "COMUM", fr = "COMMUN", es = "COMÚN", tr = "SIRADAN" },
	rarity_rare = { ru = "РЕДКОЕ", en = "RARE", pt = "RARO", fr = "RARE", es = "RARO", tr = "NADİR" },
	rarity_epic = { ru = "ЭПИЧЕСКОЕ", en = "EPIC", pt = "ÉPICO", fr = "ÉPIQUE", es = "ÉPICO", tr = "EPİK" },
	rarity_legendary = { ru = "ЛЕГЕНДАРНОЕ", en = "LEGENDARY", pt = "LENDÁRIO", fr = "LÉGENDAIRE", es = "LEGENDARIO", tr = "EFSANEVİ" },

	-- squad
	ui_hp = { ru = "Здоровье", en = "Health", pt = "Vida", fr = "Santé", es = "Salud", tr = "Can" },
	ui_xp = { ru = "Опыт", en = "XP", pt = "XP", fr = "XP", es = "XP", tr = "TP" },
	ui_promote = { ru = "ПОВЫСИТЬ", en = "PROMOTE", pt = "PROMOVER", fr = "PROMOUVOIR", es = "ASCENDER", tr = "TERFİ ET" },
	ui_specialisations = { ru = "Специализации", en = "Specialisations", pt = "Especializações", fr = "Spécialisations", es = "Especializaciones", tr = "Uzmanlıklar" },
	ui_need_rank_fmt = { ru = "Нужно звание: %s", en = "Requires rank: %s", pt = "Requer patente: %s", fr = "Grade requis : %s", es = "Requiere rango: %s", tr = "Gereken rütbe: %s" },
	ui_hire = { ru = "НАНЯТЬ", en = "HIRE", pt = "CONTRATAR", fr = "RECRUTER", es = "RECLUTAR", tr = "ASKER AL" },
	ui_new_fighter = { ru = "Новый боец", en = "New fighter", pt = "Novo lutador", fr = "Nouveau combattant", es = "Nuevo combatiente", tr = "Yeni savaşçı" },
	ui_squad_full = { ru = "Отряд укомплектован", en = "Squad is complete", pt = "Esquadrão completo", fr = "Escouade au complet", es = "Escuadrón completo", tr = "Tim tamamlandı" },
	ui_squad_hint = { ru = "Отряд сражается за секторы карты войны и растёт в званиях", en = "Your squad fights for the war map sectors and rises in rank", pt = "Seu esquadrão luta pelos setores do mapa e sobe de patente", fr = "Ton escouade se bat pour les secteurs et monte en grade", es = "Tu escuadrón lucha por los sectores del mapa y sube de rango", tr = "Timin harita sektörleri için savaşır ve rütbe atlar" },
	ui_top_rank = { ru = "Высшее звание", en = "Highest rank", pt = "Patente máxima", fr = "Grade maximum", es = "Rango máximo", tr = "En yüksek rütbe" },
	ui_final_class = { ru = "Высшая специализация", en = "Final specialisation", pt = "Especialização final", fr = "Spécialisation finale", es = "Especialización final", tr = "Son uzmanlık" },
	ui_weapons = { ru = "Оружие", en = "Weapons", pt = "Armas", fr = "Armes", es = "Armas", tr = "Silahlar" },
	ui_skill = { ru = "Навык", en = "Skill", pt = "Habilidade", fr = "Compétence", es = "Habilidad", tr = "Yetenek" },
	ui_fighter_fmt = { ru = "Боец %d", en = "Fighter %d", pt = "Lutador %d", fr = "Combattant %d", es = "Combatiente %d", tr = "Savaşçı %d" },

	-- results
	ui_victory = { ru = "ПОБЕДА", en = "VICTORY", pt = "VITÓRIA", fr = "VICTOIRE", es = "VICTORIA", tr = "ZAFER" },
	ui_defeat = { ru = "ПОРАЖЕНИЕ", en = "DEFEAT", pt = "DERROTA", fr = "DÉFAITE", es = "DERROTA", tr = "YENİLGİ" },
	ui_draw = { ru = "НИЧЬЯ", en = "DRAW", pt = "EMPATE", fr = "ÉGALITÉ", es = "EMPATE", tr = "BERABERE" },
	ui_rank_up = { ru = "ПОВЫШЕНИЕ!", en = "PROMOTED!", pt = "PROMOVIDO!", fr = "PROMU !", es = "¡ASCENDIDO!", tr = "TERFİ!" },
	ui_level_up_fmt = { ru = "Уровень командира %d!", en = "Commander level %d!", pt = "Nível de comandante %d!", fr = "Niveau de commandant %d !", es = "¡Nivel de comandante %d!", tr = "Komutan seviyesi %d!" },
	ui_reward = { ru = "НАГРАДА", en = "REWARD", pt = "RECOMPENSA", fr = "RÉCOMPENSE", es = "RECOMPENSA", tr = "ÖDÜL" },
	ui_open = { ru = "ОТКРЫТЬ", en = "OPEN", pt = "ABRIR", fr = "OUVRIR", es = "ABRIR", tr = "AÇ" },
	ui_crate_wood = { ru = "Деревянный ящик", en = "Wooden crate", pt = "Caixa de madeira", fr = "Caisse en bois", es = "Caja de madera", tr = "Ahşap sandık" },
	ui_crate_steel = { ru = "Стальной ящик", en = "Steel crate", pt = "Caixa de aço", fr = "Caisse en acier", es = "Caja de acero", tr = "Çelik sandık" },
	ui_crate_gold = { ru = "Золотой ящик", en = "Golden crate", pt = "Caixa de ouro", fr = "Caisse dorée", es = "Caja dorada", tr = "Altın sandık" },
	ui_double = { ru = "x2 НАГРАДА", en = "x2 REWARD", pt = "x2 RECOMPENSA", fr = "x2 RÉCOMPENSE", es = "x2 RECOMPENSA", tr = "x2 ÖDÜL" },
	ui_doubled = { ru = "Награда удвоена!", en = "Reward doubled!", pt = "Recompensa dobrada!", fr = "Récompense doublée !", es = "¡Recompensa duplicada!", tr = "Ödül ikiye katlandı!" },
	ui_continue = { ru = "ДАЛЕЕ", en = "CONTINUE", pt = "CONTINUAR", fr = "CONTINUER", es = "CONTINUAR", tr = "DEVAM" },
	ui_retry = { ru = "ПОВТОРИТЬ", en = "RETRY", pt = "REPETIR", fr = "REJOUER", es = "REINTENTAR", tr = "TEKRAR" },
	ui_menu = { ru = "МЕНЮ", en = "MENU", pt = "MENU", fr = "MENU", es = "MENÚ", tr = "MENÜ" },
	ui_revive = { ru = "ВОСКРЕСИТЬ", en = "REVIVE", pt = "REVIVER", fr = "RÉANIMER", es = "REVIVIR", tr = "DİRİLT" },
	ui_to_map = { ru = "НА КАРТУ", en = "TO THE MAP", pt = "AO MAPA", fr = "VERS LA CARTE", es = "AL MAPA", tr = "HARİTAYA" },
	ui_new_hat = { ru = "Новая шапка!", en = "New hat!", pt = "Novo chapéu!", fr = "Nouveau chapeau !", es = "¡Nuevo sombrero!", tr = "Yeni şapka!" },
	ui_training_xp = { ru = "Тренировка: весь отряд получает половину опыта", en = "Training: the whole squad gets half the XP", pt = "Treino: todo o esquadrão ganha metade do XP", fr = "Entraînement : toute l'escouade gagne la moitié de l'XP", es = "Entrenamiento: todo el escuadrón gana la mitad del XP", tr = "Eğitim: tüm tim deneyimin yarısını alır" },
	ui_tap_to_open = { ru = "Нажми на ящик, чтобы открыть", en = "Tap the crate to open it", pt = "Toque na caixa para abrir", fr = "Touche la caisse pour l'ouvrir", es = "Toca la caja para abrirla", tr = "Açmak için sandığa dokun" },
	ui_no_crate = { ru = "Ящик снабжения дают за победу", en = "Supply crates are given for a victory", pt = "Caixas de suprimentos são dadas na vitória", fr = "Les caisses de ravitaillement récompensent la victoire", es = "Las cajas de suministros se ganan con la victoria", tr = "İkmal sandığı zaferle kazanılır" },
	ui_squad_xp = { ru = "ОПЫТ ОТРЯДА", en = "SQUAD XP", pt = "XP DO ESQUADRÃO", fr = "XP DE L'ESCOUADE", es = "XP DEL ESCUADRÓN", tr = "TİM DENEYİMİ" },
	ui_kills_fmt = { ru = "Убито: %d", en = "Kills: %d", pt = "Abates: %d", fr = "Éliminations : %d", es = "Bajas: %d", tr = "Leş: %d" },
	ui_tutorial_done = { ru = "ОБУЧЕНИЕ ПРОЙДЕНО", en = "TRAINING COMPLETE", pt = "TREINO CONCLUÍDO", fr = "ENTRAÎNEMENT TERMINÉ", es = "ENTRENAMIENTO COMPLETADO", tr = "EĞİTİM TAMAMLANDI" },
	ui_start_campaign = { ru = "НАЧАТЬ КАМПАНИЮ", en = "START CAMPAIGN", pt = "INICIAR CAMPANHA", fr = "LANCER LA CAMPAGNE", es = "EMPEZAR CAMPAÑA", tr = "SEFERE BAŞLA" },
	ui_next_battle = { ru = "СЛЕДУЮЩИЙ БОЙ", en = "NEXT BATTLE", pt = "PRÓXIMA BATALHA", fr = "COMBAT SUIVANT", es = "SIGUIENTE BATALLA", tr = "SONRAKİ SAVAŞ" },

	-- store
	ui_store = { ru = "МАГАЗИН", en = "STORE", pt = "LOJA", fr = "BOUTIQUE", es = "TIENDA", tr = "MAĞAZA" },
	ui_free_coins_fmt = { ru = "+%d монет за рекламу", en = "+%d coins for an ad", pt = "+%d moedas por um anúncio", fr = "+%d pièces pour une pub", es = "+%d monedas por un anuncio", tr = "Reklam için +%d jeton" },
	ui_store_done = { ru = "Покупка выполнена. Спасибо!", en = "Purchase complete. Thank you!", pt = "Compra concluída. Obrigado!", fr = "Achat effectué. Merci !", es = "Compra completada. ¡Gracias!", tr = "Satın alma tamamlandı. Teşekkürler!" },
	ui_store_failed = { ru = "Покупка не прошла, попробуй ещё раз", en = "The purchase did not go through, try again", pt = "A compra não foi concluída, tente de novo", fr = "L'achat a échoué, réessaie", es = "La compra no se completó, inténtalo de nuevo", tr = "Satın alma başarısız, tekrar dene" },
	ui_store_empty = { ru = "Сейчас здесь пусто, загляни позже", en = "Nothing here right now, check back later", pt = "Nada aqui agora, volte mais tarde", fr = "Rien pour le moment, reviens plus tard", es = "No hay nada ahora, vuelve más tarde", tr = "Şu an burada bir şey yok, sonra tekrar bak" },

	-- daily reward
	ui_daily = { ru = "ЕЖЕДНЕВНАЯ НАГРАДА", en = "DAILY REWARD", pt = "RECOMPENSA DIÁRIA", fr = "RÉCOMPENSE DU JOUR", es = "RECOMPENSA DIARIA", tr = "GÜNLÜK ÖDÜL" },
	ui_day_fmt = { ru = "День %d", en = "Day %d", pt = "Dia %d", fr = "Jour %d", es = "Día %d", tr = "Gün %d" },
	ui_claim = { ru = "ЗАБРАТЬ", en = "CLAIM", pt = "PEGAR", fr = "RÉCUPÉRER", es = "RECLAMAR", tr = "AL" },
	ui_daily_hint = { ru = "Заходи каждый день: награды растут!", en = "Come back every day: rewards grow!", pt = "Volte todo dia: as recompensas crescem!", fr = "Reviens chaque jour : les récompenses grandissent !", es = "¡Vuelve cada día: las recompensas crecen!", tr = "Her gün gel: ödüller büyüyor!" },
	ui_daily_next = { ru = "Следующая награда завтра", en = "Next reward tomorrow", pt = "Próxima recompensa amanhã", fr = "Prochaine récompense demain", es = "Próxima recompensa mañana", tr = "Sonraki ödül yarın" },

	-- war map
	ui_attack = { ru = "В АТАКУ", en = "ATTACK", pt = "ATACAR", fr = "ATTAQUER", es = "ATACAR", tr = "SALDIR" },
	ui_defend = { ru = "ОБОРОНА", en = "DEFEND", pt = "DEFENDER", fr = "DÉFENDRE", es = "DEFENDER", tr = "SAVUN" },
	ui_fortify = { ru = "УКРЕПИТЬ", en = "FORTIFY", pt = "FORTIFICAR", fr = "FORTIFIER", es = "FORTIFICAR", tr = "TAHKİM ET" },
	ui_income_fmt = { ru = "+%d в ход", en = "+%d per turn", pt = "+%d por turno", fr = "+%d par tour", es = "+%d por turno", tr = "Tur başına +%d" },
	ui_enemies = { ru = "Враги", en = "Enemies", pt = "Inimigos", fr = "Ennemis", es = "Enemigos", tr = "Düşmanlar" },
	ui_defense = { ru = "Оборона", en = "Defense", pt = "Defesa", fr = "Défense", es = "Defensa", tr = "Savunma" },
	ui_income = { ru = "Доход", en = "Income", pt = "Renda", fr = "Revenu", es = "Ingresos", tr = "Gelir" },
	ui_ours = { ru = "НАШ СЕКТОР", en = "OUR SECTOR", pt = "NOSSO SETOR", fr = "NOTRE SECTEUR", es = "NUESTRO SECTOR", tr = "BİZİM SEKTÖR" },
	ui_enemy_sector = { ru = "СЕКТОР ВРАГА", en = "ENEMY SECTOR", pt = "SETOR INIMIGO", fr = "SECTEUR ENNEMI", es = "SECTOR ENEMIGO", tr = "DÜŞMAN SEKTÖRÜ" },
	ui_under_attack = { ru = "ПОД АТАКОЙ!", en = "UNDER ATTACK!", pt = "SOB ATAQUE!", fr = "ATTAQUÉ !", es = "¡BAJO ATAQUE!", tr = "SALDIRI ALTINDA!" },
	ui_not_reachable = { ru = "Сначала захвати соседний сектор", en = "Capture a neighbouring sector first", pt = "Capture um setor vizinho primeiro", fr = "Prends d'abord un secteur voisin", es = "Primero captura un sector vecino", tr = "Önce komşu bir sektörü ele geçir" },
	ui_enemy_level_fmt = { ru = "Оружие врага: ур. %d", en = "Enemy weapons: lv. %d", pt = "Armas inimigas: nv. %d", fr = "Armes ennemies : niv. %d", es = "Armas enemigas: nv. %d", tr = "Düşman silahları: sv. %d" },
	ui_difficulty = { ru = "Сложность", en = "Difficulty", pt = "Dificuldade", fr = "Difficulté", es = "Dificultad", tr = "Zorluk" },
	ui_enemy_weapons = { ru = "Оружие врага", en = "Enemy weapons", pt = "Armas inimigas", fr = "Armes ennemies", es = "Armas enemigas", tr = "Düşman silahları" },
	ui_difficulty_easy = { ru = "Лёгкий", en = "Easy", pt = "Fácil", fr = "Facile", es = "Fácil", tr = "Kolay" },
	ui_difficulty_normal = { ru = "Средний", en = "Normal", pt = "Normal", fr = "Normal", es = "Normal", tr = "Normal" },
	ui_difficulty_hard = { ru = "Сложный", en = "Hard", pt = "Difícil", fr = "Difficile", es = "Difícil", tr = "Zor" },
	ui_reward_fmt = { ru = "Награда: %s", en = "Reward: %s", pt = "Recompensa: %s", fr = "Récompense : %s", es = "Recompensa: %s", tr = "Ödül: %s" },
	ui_campaign_won = { ru = "Остров освобождён! Кампания пройдена", en = "The island is free! Campaign complete", pt = "A ilha está livre! Campanha concluída", fr = "L'île est libérée ! Campagne terminée", es = "¡La isla es libre! Campaña completada", tr = "Ada kurtarıldı! Sefer tamamlandı" },
	ui_new_campaign = { ru = "НОВАЯ КАМПАНИЯ", en = "NEW CAMPAIGN", pt = "NOVA CAMPANHA", fr = "NOUVELLE CAMPAGNE", es = "NUEVA CAMPAÑA", tr = "YENİ SEFER" },

	-- battle HUD
	ui_weapons_q = { ru = "ОРУЖИЕ", en = "WEAPONS", pt = "ARMAS", fr = "ARMES", es = "ARMAS", tr = "SİLAHLAR" },
	ui_wind = { ru = "Ветер", en = "Wind", pt = "Vento", fr = "Vent", es = "Viento", tr = "Rüzgâr" },
}
