/* Проект «Секреты Темнолесья»
 * Цель проекта: изучить влияние характеристик игроков и их игровых персонажей 
 * на покупку внутриигровой валюты «райские лепестки», а также оценить 
 * активность игроков при совершении внутриигровых покупок
 * 
 * Автор: Оксана Блюхерова
 * Дата: 21.11.2025
*/

-- Часть 1. Исследовательский анализ данных
-- Задача 1. Исследование доли платящих игроков

-- 1.1. Доля платящих пользователей по всем данным:
-- Для расчетов в блоке SELECT использована условная конструкция CASE для вычисления количества платящих пользователей (считаем, если поле payer = 1)
--(Использовала условную конструкцию, чтобы избежать 2 CTE или 2 подзапросов с расчетом сначала для всех данных, а потом отфильтрованных (двойное сканирование таблицы))
-- Результат подзапроса явно приведен к дробному числу с фиксированной точностью, чтобы исключить ошибки при делении и сразу округлить результат до 2 знаков после запятой

SELECT  
	COUNT(CASE WHEN payer = 1 THEN 1 END) AS payer_amount,
	COUNT(*) AS total_player_amount,
  	(COUNT(CASE WHEN payer = 1 THEN 1 END) / COUNT(*)::NUMERIC)::NUMERIC(9, 4) AS payer_share
FROM fantasy.users;


-- 1.2. Доля платящих пользователей в разрезе расы персонажа:
-- К таблице users присоединена таблица race, чтобы можно было отобразить название расы, данные сгруппированы по расе
-- В запросе рассчитано общее кол-во пользователей каждой расы, кол-во платящих игроков каждой расы (сумма признака 1),
-- А также среднее кол-во платящих пользователей как среднее значение (то есть доля от 1)

SELECT 
	r.race,
	COUNT(id) AS total_players_amount_by_race,
	SUM(payer) AS payer_amount_by_race,
	AVG(payer)::NUMERIC(5 ,4) AS payer_race_share
FROM fantasy.users u
LEFT JOIN fantasy.race r ON u.race_id = r.race_id
GROUP BY r.race
ORDER BY payer_race_share DESC;



-- Задача 2. Исследование внутриигровых покупок
-- 2.1. Статистические показатели по полю amount:
-- В запросе рассчитаны основные показатели по полю amount
-- Для нецелочисленных значений (среднее арифметическое и стандартное отклонение) проведено округление до 2 знаков
SELECT 
	COUNT(amount) AS purchases_count,
	SUM(amount:: NUMERIC) AS purchases_sum,
	MIN(amount) AS min_purchase,
	MAX(amount) AS max_purchase,
	AVG(amount)::NUMERIC(10, 2) AS avg_purchase_amount,
	PERCENTILE_CONT(0.5)WITHIN GROUP ( ORDER BY amount)::NUMERIC(8, 2)  AS median_purchase_amount,
	stddev(amount)::NUMERIC(10, 2) AS stdev
FROM fantasy.events
UNION --расчет тех же показателей без учета покупок на сумму 0
SELECT 
	COUNT(amount) AS purchases_count,
	SUM(amount:: NUMERIC) AS purchases_sum,
	MIN(amount) AS min_purchase,
	MAX(amount) AS max_purchase,
	AVG(amount)::NUMERIC(10, 2) AS avg_purchase_amount, 
	PERCENTILE_CONT(0.5) WITHIN GROUP ( ORDER BY amount)::NUMERIC(8, 2) AS median_purchase_amount,
	stddev(amount)::NUMERIC(10, 2) AS stdev
FROM fantasy.events
WHERE amount > 0; 


-- 2.2. Аномальные нулевые покупки:
-- Через FILTER отобраны покупки с суммой 0 и высчитано их количество, далее рассчитана доля от все покупок
SELECT 
	COUNT(*) FILTER (WHERE amount = 0) AS zero_purchases_count,
	(COUNT(*) FILTER (WHERE amount = 0) / COUNT(*)::NUMERIC)::NUMERIC(7,6) AS zero_purchases_share
FROM fantasy.events;


-- 2.3. Популярные эпические предметы:
-- В первом CTE total_purchases_stat рассчитано общее кол-во покупок и общее число пользователей с предварительной фильтрацией по сумме > 0
-- Во втором CTE items_and_users_purchases_stat после фильтрации суммы покупок > 0 собрана статистика по количеству покупок и количеству уникальных пользователей в разрезе товара
-- В основном запросе к результатам CTE со статистикой по товарам и пользователям в разрезе категорий присоединена таблица items, чтобы вывести более понятные названия товаров 
-- Через CROSS JOIN размножена информация об общей сумме продаж и количестве пользователей
-- В основном запросе выведены поля с кодом товара, названием, количеством покупок этого товара, количество пользователей, купивших этот товар
-- Также рассчитаны доли кол-ва покупок от общего числа покупок и доля пользователей, купивших конкретный товар от общего числа пользователей 
-- (при делении знаменатель явно приведен к нецелочисленному значению).
-- Округление не использовалось, чтобы не потерять информацию о совсем маленьких долях
WITH total_purchases_stat AS (
	SELECT 
		COUNT(*) AS total_purchases_count,
		COUNT(DISTINCT id) AS total_users_count
	FROM fantasy.events e
	WHERE amount > 0),
items_and_users_purchases_stat AS( 
	SELECT 
		item_code,
		COUNT(amount) AS purchased_item_count,
		COUNT(DISTINCT id) AS users_bought_count
	FROM fantasy.events
	WHERE amount > 0 
	GROUP BY item_code)
SELECT
	i.game_items,
	ips.purchased_item_count, 
	ips.users_bought_count,
	(ips.purchased_item_count / tps.total_purchases_count::NUMERIC)::NUMERIC(10, 9) AS items_purchases_total_share,
	(ips.users_bought_count / tps.total_users_count::NUMERIC)::NUMERIC(9, 8) AS users_share,
	(ips.purchased_item_count / ips.users_bought_count::NUMERIC)::NUMERIC(5, 2) AS avg_items_per_user
FROM items_and_users_purchases_stat ips
LEFT JOIN fantasy.items i ON ips.item_code = i.item_code
CROSS JOIN total_purchases_stat tps
ORDER BY ips.users_bought_count DESC;

-- Дополнительная выгрузка товаров без продаж 
SELECT i.game_items
FROM fantasy.items i 
LEFT JOIN fantasy.events e ON i.item_code = e.item_code 
WHERE e.transaction_id IS NULL;

-- Сравнение ТОП-5 популярных товаров среди платящих и среди неплатящих пользователей
WITH purchases_data_by_item AS (
	SELECT 
		e.item_code,
		COUNT(DISTINCT u.id) FILTER (WHERE u.payer = 1) AS payers_count,
		COUNT(DISTINCT u.id) FILTER (WHERE u.payer = 0) AS non_payers_count
	FROM fantasy.users u
	LEFT JOIN fantasy.events e ON u.id = e.id
	WHERE item_code IS NOT NULL
		AND amount > 0
	GROUP BY e.item_code),
total_purchases AS (
	SELECT
	COUNT(DISTINCT u.id) FILTER (WHERE u.payer = 1) AS total_payers_count,
	COUNT(DISTINCT u.id) FILTER (WHERE u.payer = 0) AS total_non_payers_count
	FROM fantasy.users u
	LEFT JOIN fantasy.events e ON u.id = e.id
	WHERE e.item_code IS NOT NULL
		AND e.amount > 0
	)
SELECT 
	i.game_items,
	payers_count,
	non_payers_count,
	ROUND(payers_count * 100.0 / total_payers_count, 2) AS payer_share,
	ROUND(non_payers_count * 100.0 / total_non_payers_count, 2) AS non_payer_share,
	ROUND(payers_count * 100.0 / total_payers_count - 
	non_payers_count * 100.0 / total_non_payers_count, 2) AS share_difference
FROM purchases_data_by_item pd
LEFT JOIN fantasy.items i ON pd.item_code = i.item_code
CROSS JOIN total_purchases
ORDER BY share_difference ASC;
	
-- Часть 2. Решение ad hoc-задачи
-- Задача: Зависимость активности игроков от расы персонажа:
-- В первом CTE users_stat рассчитаны количество платящих (признак payer = 1) и всех пользователей по таблице users, данные сгруппированы по расе
-- Во втором CTE высчитано кол-во пользователей с ненулевыми суммами, кол-во платящих пользователей среди них и рассчитана доля платящих среди пользователей с транзакциями в разрезе расы
-- В третьем CTE purchases_race_stat после фильтрации по полю amount > 0 рассчитаны кол-во покупок, сумма покупок, и количество уникальных пользователей, совершивших покупку в разрезе расы
-- В основном запросе к таблице с данными о пользователях по расам присоединена итоговая таблица из CTE с данными по покупкам, а также присоединены таблицы с расами и расчетами доли платящих среди пользователей с транзакциями
-- Выведены поля расы, кол-во зарегистрированных игроков в разрезе расы, кол-во пользователей совершивших транзакции
-- Рассчитаны доля игроков, совершавших транзакции среди всех зарегистрированных пользователей
-- Доля платящих игроков, среднее кол-во покупок на 1 пользователя, средняя стоимость покупки на пользователя среди пользователей совершавших транзакции
-- Средняя общая стоимость всех покупок на пользователя
WITH total_race_stat AS(
	SELECT 
		race_id,
		COUNT(*) AS total_race_player --кол-во зарегистрированных пользователей в разрезе расы
	FROM fantasy.users
	GROUP BY race_id),
users_payment_stat AS (
	SELECT 
		id, 
		SUM(amount::NUMERIC) AS users_total_spending
	FROM fantasy.events
	WHERE amount > 0
	GROUP BY id
),
users_stat AS( 
	SELECT
		race_id,
		COUNT(*) AS users_with_transactions_count, --кол-во пользователей с транзакциями
		COUNT(*) FILTER (WHERE payer = 1) AS payer_with_transaction_count, --кол-во платящих пользователей, совершавших транзакции
		(COUNT(*) FILTER (WHERE payer = 1) / COUNT(*):: float)::NUMERIC(5,4) AS users_with_transactions_by_payers_share, --доля платящих среди пользователей с транзакциями
		PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY ups.users_total_spending) AS median_sum_per_user -- медианная трата на пользователя
	FROM fantasy.users 
	LEFT JOIN users_payment_stat ups USING (id)
	WHERE id IN (SELECT 
					id 
				FROM fantasy.events
				WHERE amount > 0)
	GROUP BY race_id),
purchases_race_stat AS (
	SELECT 
		u.race_id,
		COUNT(e.transaction_id ) AS user_transaction_amount, --кол-во покупок в разрезе расы 
		SUM(amount:: NUMERIC) AS users_purchasing_sum, --сумма покупок в разрезе расы
		COUNT(DISTINCT e.id) AS users_amount_with_purchases, --кол-во пользователей с покупками
		PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY e.amount) AS median_amount_per_purchase -- медианная трата на транзакцию
	FROM fantasy.users u
	LEFT JOIN fantasy.events e USING (id)
	WHERE amount > 0
	GROUP BY u.race_id)
SELECT 
	r.race, 
	rs.total_race_player, --общее кол-во зарегистрированных игроков
	u.users_with_transactions_count, --кол-во игроков, которые совершают внутриигровые покупки
	(u.users_with_transactions_count / rs.total_race_player::NUMERIC)::NUMERIC(8, 4) AS users_with_transaction_share, --доля игроков, совершивших внутриигровые покупки от общего кол-ва зарегистрированных игроков 
	u.users_with_transactions_by_payers_share, --доля платящих игроков среди игроков, которые совершили внутриигровые покупки
	(p.user_transaction_amount / u.users_with_transactions_count::NUMERIC)::NUMERIC(8,2) AS avg_amount_of_purchases_per_users_with_transactions, --среднее кол-во покупок на одного игрока, совершившего внутриигровые покупки
	(p.users_purchasing_sum / p.user_transaction_amount::NUMERIC)::NUMERIC (6,2) AS avg_amount_per_purchase_user_with_transaction, --средняя  стоимость одной покупки на одного игрока, совершившего внутриигровые покупки
	median_amount_per_purchase::NUMERIC (6,2),
	(p.users_purchasing_sum / u.users_with_transactions_count::NUMERIC)::NUMERIC (9,2) AS avg_sum_per_user_with_transaction, --средняя суммарная стоимость всех покупок на одного игрока, совершившего внутриигровые покупки
	median_sum_per_user::NUMERIC (9,2)
FROM total_race_stat rs
LEFT JOIN fantasy.race r USING(race_id)
LEFT JOIN purchases_race_stat p USING(race_id)
LEFT JOIN users_stat u USING(race_id)
ORDER BY u.users_with_transactions_count DESC;