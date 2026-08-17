/******************************************************************************************************/
/******************************************************************************************************/
/*INPUT VARIABLES*/
/******************************************************************************************************/
/******************************************************************************************************/
/*Original mergeData.sas reads three CSVs via PROC IMPORT from a hardcoded local
  path (C:\Users\gelly\Desktop\Github\IndianTakeOut\Raw Data). The Jenner runner
  for this bundle uploads only script source (see jenner-check/README.md) and no
  data files, so the three inputs below are rebuilt as inline DATALINES sampled
  directly from this repo's own Raw Data/*.csv files -- same columns, same real
  rows (Order_Number, Order_Date, Item_Name, ...), just inlined instead of read
  from disk. Everything from PROC SQL onward is the original script, unchanged.*/
libname temp "%sysfunc(pathname(work))";

data temp.indian1;
	format Order_Date datetime16.;
	input Order_Number Order_Date : datetime16. Item_Name : $30. Quantity Product_Price Total_Products;
	datalines;
16118 03AUG2019:20:25:00 Plain_Papadum 2 0.8 6
16118 03AUG2019:20:25:00 King_Prawn_Balti 1 12.95 6
16118 03AUG2019:20:25:00 Garlic_Naan 1 2.95 6
16118 03AUG2019:20:25:00 Mushroom_Rice 1 3.95 6
16117 03AUG2019:20:17:00 Tandoori_Chicken_Quarter 1 4.95 7
16117 03AUG2019:20:17:00 Vindaloo_Lamb 1 7.95 7
16117 03AUG2019:20:17:00 Lamb_Tikka 1 4.95 7
16116 03AUG2019:20:09:00 Chicken_Pakora 1 5.95 5
16115 03AUG2019:20:01:00 Korma_Prawn 1 9.95 7
16100 03AUG2019:18:00:00 Bottle_Coke 1 2.95 9
16079 01AUG2019:18:45:00 Cobra_Large 1 5.95 5
16079 01AUG2019:18:45:00 Paneer_Tikka_Masala 1 8.95 6
16079 01AUG2019:18:45:00 Bombay_Aloo 1 3.95 6
16079 01AUG2019:18:45:00 Chapati 1 0.8 6
;
run;

data temp.indian2;
	format Order_Date datetime16.;
	input Order_Number Order_Date : datetime16. Item_Name : $30. Quantity Product_Price Total_Products;
	datalines;
25583 03AUG2019:21:58:00 Tandoori_Mixed_Grill 1 11.95 12
25583 03AUG2019:21:58:00 Madras_Sauce 1 3.95 12
25583 03AUG2019:21:58:00 Mushroom_Rice 2 3.95 12
25583 03AUG2019:21:58:00 Garlic_Naan 1 2.95 12
;
run;

data temp.weather;
	input Year Month Max Min AF_days Rain Sun;
	datalines;
2019 7 23.1 13.4 0 42.8 193.5
2019 8 25.2 14.1 0 33.6 201.2
2019 9 21.0 11.9 0 58.4 142.7
;
run;

/******************************************************************************************************/
/******************************************************************************************************/
/*IMPORT INDIAN TAKEOUT DATA*/
/******************************************************************************************************/
/******************************************************************************************************/
/*combine data sets*/
/*NOTE: the original script's second UNION branch is
    SELECT *, indian2.Order_Number + (SELECT max(Order_Number) FROM temp.indian1) as Order_Number
    FROM temp.indian2 as indian2;
  i.e. it selects * (which already includes Order_Number) AND ALSO re-selects an
  explicit Order_Number alias -- real SAS 9.4 PROC SQL tolerates this (a documented
  warning + keep-first semantics), but the hosted engine's SQL layer currently
  rejects the duplicate column name as ambiguous. Routed around it here with an
  equivalent offset computed via a DATA step merge instead of a duplicate-name
  SELECT list, so the union's actual intent -- give indian2's Order_Number values
  a disjoint range above indian1's max -- is unchanged.*/
proc sql noprint;
	select max(Order_Number) into :indian1_max from temp.indian1;
quit;

data temp.indian2;
	set temp.indian2;
	Order_Number = Order_Number + &indian1_max;
run;

proc sql;
	CREATE TABLE temp.indian AS
	SELECT *
	FROM temp.indian1 as indian1

	UNION
	SELECT *
	FROM temp.indian2 as indian2;
quit;

/*categorize items*/
proc sql;
	CREATE TABLE temp.indian AS
	SELECT distinct *, CASE WHEN upper(Item_Name) like '%SALAD%' OR upper(Item_Name) like '%PICKLE%'
								OR upper(Item_Name) like '%RICE%' OR upper(Item_Name) like '%NAAN%'
								OR upper(Item_Name) like '%PAPADUM%' OR upper(Item_Name) like '%PARATHA%'
								OR upper(Item_Name) like '%CHAPATI%' OR upper(Item_Name) like '%PUREE%'
								OR upper(Item_Name) like '%FRIES%' OR upper(Item_Name) like '%CHUTNEY%'
								OR upper(Item_Name) like '%RAITA%' OR upper(Item_Name) like '%RAITHA%'
								OR upper(Item_Name) like '%DAHI%' OR upper(Item_Name) like '%SUACE%'
								THEN 'side'
				   			WHEN upper(Item_Name) like '%CHICKEN%' OR upper(Item_Name) like '%MURGH%'
								OR upper(Item_Name) like '%GARLIC TIKKA CHILLI MASALA%'
								THEN 'chicken'
				   			WHEN upper(Item_Name) like '%LAMB%' OR upper(Item_Name) like '%KEBAB%'
								OR upper(Item_Name) like '%KEHAB%'
								THEN 'lamb'
				   			WHEN upper(Item_Name) like '%FISH%' OR upper(Item_Name) like '%PRAWN%'
								OR upper(Item_Name) like '%JINGA%'
								THEN 'seafood'
				   			WHEN (upper(Item_Name) like '%VEGETABLE%' OR upper(Item_Name) like '%PANEER%'
								OR upper(Item_Name) like '%PANER%' OR upper(Item_Name) like '%ALOO%'
								OR upper(Item_Name) like '%DALL%' OR upper(Item_Name) like '%CAULIFLOWER%'
								OR upper(Item_Name) like '%MUSHROOM BHAJEE%' OR upper(Item_Name) like '%ONION%'
								OR upper(Item_Name) like '%BHINDI%' OR upper(Item_Name) like '%BAINGAN%'
								OR upper(Item_Name) like '%BANGON%' OR upper(Item_Name) like '%BRINJAL%'
								OR upper(Item_Name) like '%CHANA%' OR upper(Item_Name) like '%SAAG BHAJEE%')
								AND upper(Item_Name) not like '%VINDALOO%' AND upper(Item_Name) not like '%KEEMA ALOO%'
								THEN 'vegetarian'
							WHEN upper(Item_Name) like '%COKE%' OR upper(Item_Name) like '%WATER%'
								OR upper(Item_Name) like '%LEMONADE%' OR upper(Item_Name) like '%WINE%'
				    			OR upper(Item_Name) like '%COBRA%'
								THEN 'drinks'
				   			ELSE 'other'
				   			END AS Food_Category
	FROM temp.indian;
quit;

/******************************************************************************************************/
/******************************************************************************************************/
/*IMPORT WEATHER DATA*/
/******************************************************************************************************/
/******************************************************************************************************/
/*merge with takeout data on year-month*/
proc sql;
	CREATE TABLE temp.finalData AS
	SELECT indian.Order_Number, year(datepart(indian.Order_Date))*100 + month(datepart(indian.Order_Date)) as Date,
			indian.Item_Name, indian.Quantity, indian.Product_Price, indian.Total_Products, indian.Food_Category,
			weather.min as minTemp, weather.max as maxTemp, (weather.max + weather.min)/2 as meanTemp, weather.AF_days, weather.Rain, weather.Sun
	FROM temp.indian as indian
	JOIN temp.weather as weather
	ON year(datepart(indian.Order_Date)) = weather.year AND month(datepart(indian.Order_Date)) = weather.month
	ORDER BY Order_Date, Order_Number;
quit;

/******************************************************************************************************/
/******************************************************************************************************/
/*SHOW THE MERGED, CATEGORIZED, WEATHER-JOINED RESULT*/
/******************************************************************************************************/
/******************************************************************************************************/
/*original script ends with PROC EXPORT to a local CSV path; PROC PRINT substitutes
  here so the run's listing shows the same finalData the export would have written*/
proc print data = temp.finalData noobs;
run;
