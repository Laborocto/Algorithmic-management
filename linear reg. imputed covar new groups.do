***********************************************************
*** 1. DATA CLEANING **************************************
***********************************************************

drop if employment___4 == 1
drop if missing(kessler_nervous) & missing(sleep1) & missing(back_pain) & missing(headaches) & missing(injury)
keep if occupation == 1 | occupation == 2
drop if gender > 2

replace income = . if income == 9
replace union = . if union == 3

foreach x of varlist am_direction am_direction_force am_pace am_workhourss ///
                 am_locate am_surveillance am_monitor_driving ///
                 am_evaluate am_feedback am_grades_workhours am_termination {
    replace `x' = . if `x' == 4 
}

***********************************************************
*** 2. COUNTRY OF BIRTH GROUPING (NOT IMPUTED) ************
***********************************************************

capture confirm numeric variable country_birthtopp
if _rc {
    display "country_birth is string, creating numeric version..."
    gen country_birth_num = real(country_birth)
}
else {
    display "country_birth is already numeric, creating a copy..."
    gen country_birth_num = country_birth
}

gen birth_group_3_cat = .
replace birth_group_3_cat = 3 if birthcountry_sweden == 1
replace birth_group_3_cat = 1 if birthcountry_sweden == 2 & ///
    inlist(country_birth_num, 243, 244, 255, 256, 259, 280, 282, 335)
replace birth_group_3_cat = 2 if birthcountry_sweden == 2 & missing(birth_group_3_cat)

label define birth_group_3_cat 1 "Europe & OECD" 2 "Other (Non-OECD)" 3 "Sweden"
label values birth_group_3_cat birth_group_3_cat
label variable birth_group_3_cat "Country of Birth (Grouped)"

***********************************************************
*** 3. MULTIPLE IMPUTATION *******************************
***********************************************************

mi set mlong

mi register imputed ///
    am_direction am_direction_force am_pace am_workhourss am_locate am_surveillance am_monitor_driving ///
    am_evaluate am_feedback am_grades_workhours am_termination sleep1 neckshoulder_pain ///
    back_pain hand_pain headaches kessler_nervous kessler_hopeless kessler_restless kessler_depressed ///
    kessler_effort kessler_worthless age education income tenure union size_company ///
    contract_type_2 contract_type

set seed 12345

mi impute chained (pmm, knn(5)) ///
    am_direction am_direction_force am_pace am_workhourss am_locate am_surveillance am_monitor_driving ///
    am_evaluate am_feedback am_grades_workhours am_termination sleep1 neckshoulder_pain ///
    back_pain hand_pain headaches kessler_nervous kessler_hopeless kessler_restless kessler_depressed ///
    kessler_effort kessler_worthless age education income tenure union size_company ///
    contract_type_2 contract_type, add(30)

***********************************************************
*** 4. CREATE GROUPS AND INDEX VARIABLES ******************
***********************************************************

* Education group
mi passive: gen edu_group = .
mi passive: replace edu_group = 1 if inlist(education, 1, 2)
mi passive: replace edu_group = 2 if education == 3
mi passive: replace edu_group = 3 if inlist(education, 4, 5)
label define edu_group_lbl 1 "≤ Primary" 2 "High school" 3 "≥ Bachelor's"
label values edu_group edu_group_lbl

* Age group
mi passive: gen age_group = .
mi passive: replace age_group = 1 if inlist(age, 2, 3)
mi passive: replace age_group = 2 if inlist(age, 4, 5)
mi passive: replace age_group = 3 if inlist(age, 6, 7)
label define age_group_lbl 1 "18–35" 2 "36–55" 3 "≥56"
label values age_group age_group_lbl

* Tenure group
mi passive: gen tenure_group = .
mi passive: replace tenure_group = 1 if tenure == 1
mi passive: replace tenure_group = 2 if tenure == 2
mi passive: replace tenure_group = 3 if inlist(tenure, 3, 4, 5)
label define tenure_group_lbl 1 "<1 year" 2 "1–3 years" 3 "≥4 years"
label values tenure_group tenure_group_lbl

* Company size group
mi passive: gen size_group = .
mi passive: replace size_group = 1 if inlist(size_company, 1, 2)
mi passive: replace size_group = 2 if size_company == 3
mi passive: replace size_group = 3 if size_company == 4
label define size_group_lbl 1 "≤10 employees" 2 "11–100" 3 "100+"
label values size_group size_group_lbl

* Income group
mi passive: gen income_group = .
mi passive: replace income_group = 1 if inlist(income, 1, 2, 3)
mi passive: replace income_group = 2 if income == 4
mi passive: replace income_group = 3 if income == 5
mi passive: replace income_group = 4 if inlist(income, 6, 7, 8)
label define income_group_lbl 1 "<25 000" 2 "25–35 000" 3 "35.5–45 000" 4 ">45 000"
label values income_group income_group_lbl
label variable income_group "Grouped Monthly Income"

* Categorical variable labels
label define contract_type2_lbl 1 "Full-time" 2 "Part-time >75%" 3 "Part-time 50–75%" 4 "Part-time <50%"
label values contract_type_2 contract_type2_lbl

label define contract_type_lbl 1 "Permanent" 2 "Fixed-term" 3 "Probation"
label values contract_type contract_type_lbl

label define union_lbl 1 "Union member" 2 "Not a member"
label values union union_lbl

***********************************************************
*** 5. CREATE INDEX & STANDARDIZE ************************
***********************************************************

mi passive: egen Taskalloc = rowmean(am_direction am_pace)
mi passive: egen Scheduling = rowmean(am_workhourss am_grades_workhours)
mi passive: egen Monitoring = rowmean(am_locate am_surveillance)
mi passive: egen Evaluating = rowmean(am_evaluate am_feedback am_termination)

mi passive: egen distress = rowmean(kessler_nervous kessler_hopeless kessler_restless ///
                                    kessler_depressed kessler_effort kessler_worthless)

mi passive: egen paintotal = rowmean(neckshoulder_pain back_pain hand_pain headaches)

mi passive: gen serious_injury = .
mi passive: replace serious_injury = 1 if injury == 1 & sickness_leave == 1
mi passive: replace serious_injury = 0 if injury == 0 | (injury == 1 & sickness_leave == 0)

mi passive: egen sleep = rowmean(sleep1)

foreach var in Taskalloc Scheduling Monitoring Evaluating {
    mi passive: egen z_`var' = std(`var')
}
mi passive: egen z_distress = std(distress)
mi passive: egen z_sleep = std(sleep)
mi passive: egen z_pain = std(paintotal)
mi passive: egen z_injury = std(serious_injury)

***********************************************************
*** 6. REGRESSIONER (MI ESTIMATE) *************************
***********************************************************

* Unstandardized
mi estimate: regress distress Taskalloc Scheduling Monitoring Evaluating ///
    i.gender i.age_group i.edu_group i.income_group i.tenure_group i.union i.size_group ///
    i.birth_group_3_cat i.occupation i.contract_type_2 i.contract_type

mi estimate: regress sleep Taskalloc Scheduling Monitoring Evaluating ///
    i.gender i.age_group i.edu_group i.income_group i.tenure_group i.union i.size_group ///
    i.birth_group_3_cat i.occupation i.contract_type_2 i.contract_type

mi estimate: regress paintotal Taskalloc Scheduling Monitoring Evaluating ///
    i.gender i.age_group i.edu_group i.income_group i.tenure_group i.union i.size_group ///
    i.birth_group_3_cat i.occupation i.contract_type_2 i.contract_type

mi estimate: regress serious_injury Taskalloc Scheduling Monitoring Evaluating ///
    i.gender i.age_group i.edu_group i.income_group i.tenure_group i.union i.size_group ///
    i.birth_group_3_cat i.occupation i.contract_type_2 i.contract_type

* Standardized
mi estimate: regress z_distress z_Taskalloc z_Scheduling z_Monitoring z_Evaluating ///
    i.gender i.age_group i.edu_group i.income_group i.tenure_group i.union i.size_group ///
    i.birth_group_3_cat i.occupation i.contract_type_2 i.contract_type

mi estimate: regress z_sleep z_Taskalloc z_Scheduling z_Monitoring z_Evaluating ///
    i.gender i.age_group i.edu_group i.income_group i.tenure_group i.union i.size_group ///
    i.birth_group_3_cat i.occupation i.contract_type_2 i.contract_type

mi estimate: regress z_pain z_Taskalloc z_Scheduling z_Monitoring z_Evaluating ///
    i.gender i.age_group i.edu_group i.income_group i.tenure_group i.union i.size_group ///
    i.birth_group_3_cat i.occupation i.contract_type_2 i.contract_type

mi estimate: regress z_injury z_Taskalloc z_Scheduling z_Monitoring z_Evaluating ///
    i.gender i.age_group i.edu_group i.income_group i.tenure_group i.union i.size_group ///
    i.birth_group_3_cat i.occupation i.contract_type_2 i.contract_type

	***********************************************************
*** 7. DIAGNOSTICS: RESIDUAL ANALYSIS ON FIRST IMPUTATION *
***********************************************************


* Run linear regression on the first imputed dataset (m=0)
mi xeq 0: regress distress Taskalloc Scheduling Monitoring Evaluating ///
    i.gender i.age_group i.edu_group i.income_group i.tenure_group i.union i.size_group ///
    i.birth_group_3_cat i.occupation i.contract_type_2 i.contract_type

* Predict residuals and fitted values
mi xeq 0: predict resid_distress, resid
mi xeq 0: predict fitted_distress, xb

* Drop missing predicted values for diagnostic tests
mi xeq 0: keep if !missing(resid_distress, fitted_distress)

* Test for heteroskedasticity
mi xeq 0: estat hettest

* Histogram of residuals with normal curve
mi xeq 0: histogram resid_distress, normal title("Histogram of Residuals")

* Q-Q plot for normality
mi xeq 0: qnorm resid_distress

* Shapiro-Wilk test for normality
mi xeq 0: swilk resid_distress

* Plot residuals vs fitted values
mi xeq 0: scatter resid_distress fitted_distress, ///
    yline(0) title("Residuals vs Fitted Values") ///
    xtitle("Fitted Values") ytitle("Residuals")
