# Builds data/combined_counties.csv (one row per US county) from data/raw/.
# Sources are joined on county code or county name, never on row order: the
# sources sort counties differently ("St. Clair" vs "Shelby").
#
# Run from the repository root: Rscript build_dataset.R

read_raw <- function(file, ...) {
  read.csv(file.path("data/raw", file), fileEncoding = "latin1",
           check.names = FALSE, colClasses = "character", strip.white = TRUE, ...)
}
num <- function(x) as.numeric(gsub(",", "", x))

# --- Census population estimates: the base table ------------------------------
census <- read_raw("population_estimates.csv")
census <- census[as.integer(census$SUMLEV) == 50 &
                 census$STNAME != "District of Columbia", ]
census$fips <- as.integer(census$STATE) * 1000L + as.integer(census$COUNTY)
census_cols <- c("POPESTIMATE2019", "NPOPCHG_2019", "BIRTHS2019", "DEATHS2019",
                 "NATURALINC2019", "INTERNATIONALMIG2019", "DOMESTICMIG2019",
                 "NETMIG2019", "RESIDUAL2019", "GQESTIMATES2019", "RBIRTH2019",
                 "RDEATH2019", "RNATURALINC2019", "RINTERNATIONALMIG2019",
                 "RDOMESTICMIG2019", "RNETMIG2019")
out <- census[c("STNAME", "CTYNAME")]
out[census_cols] <- lapply(census[census_cols], num)

# --- BEA personal income: joined on FIPS code ---------------------------------
bea <- read_raw("personal_income.csv", skip = 4)
names(bea) <- c("fips", "name", "income")
bea <- bea[grepl("^[0-9]+$", bea$fips) & bea$income != "(NA)", ]
bea$fips <- as.integer(bea$fips)
bea$income <- num(bea$income)
income <- bea$income[match(census$fips, bea$fips)]

# BEA reports some Virginia independent cities (and Maui + Kalawao, HI) only as
# a combined area, e.g. "Augusta, Staunton + Waynesboro, VA*". The area's income
# is split evenly between its members.
state_of <- c(HI = "Hawaii", VA = "Virginia")
for (i in which(grepl("+", bea$name, fixed = TRUE))) {
  label <- sub("\\*$", "", bea$name[i])
  state <- state_of[[sub(".*, ", "", label)]]
  members <- trimws(strsplit(sub(", [A-Z]{2}$", "", label), "[,+]")[[1]])
  rows <- vapply(members, function(m) {
    # Fairfax, Roanoke etc. exist as both a county and a city; take the one that
    # has no income row of its own.
    names_ok <- tolower(census$CTYNAME) %in% tolower(paste0(m, c("", " County", " city")))
    hit <- which(census$STNAME == state & names_ok & is.na(income))
    if (length(hit) > 1) hit <- hit[grepl(" County$", census$CTYNAME[hit])]
    if (length(hit) != 1) stop("Cannot place '", m, "' from '", label, "'")
    hit
  }, integer(1))
  income[rows] <- bea$income[i] / length(members)
}
stopifnot(!anyNA(income))
out[["Personal income (Thousands of dollars) "]] <- income

# --- Firearm fatalities: joined on state + county name ------------------------
short_name <- function(x) {
  x <- sub(" (County|Parish|City and Borough|Borough|Census Area|Municipality)$", "", x)
  tolower(x)
}
# Counties whose names are spelled differently in the two sources.
aliases <- c("lasalle" = "la salle", "do\u00f1a ana" = "dona ana")

deaths <- read_raw("firearm_fatalities.csv")
death_key <- paste(deaths$State, short_name(deaths$County))
name <- short_name(census$CTYNAME)
fix <- census$STNAME %in% c("Louisiana", "New Mexico") & name %in% names(aliases)
name[fix] <- aliases[name[fix]]
idx <- match(paste(census$STNAME, name), death_key)
stopifnot(!anyNA(idx), !anyDuplicated(idx), length(idx) == nrow(deaths))
out$NumFirearmFatalities <- num(deaths[["# Firearm Fatalities"]][idx])
for (g in c("AIAN", "Asian", "Black", "Hispanic", "White")) out[[g]] <- num(deaths[[g]][idx])

# --- Registered guns: only published per state --------------------------------
# The raw file holds state total / number of counties it listed. Recover the state
# total and spread it over every county in the Census table. (One Arizona row
# disagrees with the other 14, so the state's most common value is used.)
guns <- read_raw("registered_guns.csv")
state_total <- tapply(guns[["Average Number of guns"]], guns$State, function(x) {
  round(as.numeric(names(which.max(table(x)))) * length(x))
})
n_counties <- table(census$STNAME)
out$AVGTotalGuns <- as.numeric(state_total[census$STNAME] / n_counties[census$STNAME])
stopifnot(!anyNA(out$AVGTotalGuns))

write.csv(out, "data/combined_counties.csv", row.names = FALSE, na = "",
          quote = FALSE, fileEncoding = "UTF-8")
cat("Wrote", nrow(out), "counties;", sum(!is.na(out$NumFirearmFatalities)),
    "have fatality data\n")
