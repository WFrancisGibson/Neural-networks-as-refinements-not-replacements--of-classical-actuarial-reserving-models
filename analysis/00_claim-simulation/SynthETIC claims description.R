source(here::here("analysis", "00_setup.R"))
tab_dir <- file.path(paths$tables, "00_claim-simulation/data-description")
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

n <- cfg$data$n_dev

port <- synthetic_portfolio(file.path(paths$raw, cfg$data$dir), n)
claims <- port$claims
trans <- port$trans
claims$AY <- claims$occurrence_period

n_rep <- claims[, .N, keyby = .(AY, rep_delay = pmin(rep_delay, n))]
tri_n <- matrix(0, n, n + 1, dimnames = list(AY = 1:n, T = 0:n))
tri_n[cbind(n_rep$AY, n_rep$rep_delay + 1)] <- n_rep$N
t_max <- max(n_rep$rep_delay)
reported <- data.frame(AY = 1:n,
                       upper_triangle(tri_n)[, 1:(t_max + 1)],
                       reported = rowSums(upper_triangle(tri_n), na.rm = TRUE),
                       unreported = rowSums(lower_triangle(tri_n),
                                            na.rm = TRUE),
                       check.names = FALSE)
names(reported)[2:(t_max + 2)] <- paste0("T", 0:t_max)
reported

fwrite(reported, file.path(tab_dir, "synthetic_data_t07_reported_claims.csv"))

claims$report_period <- claims$AY + claims$rep_delay
trans$development_year <- trans$payment_period - trans$occurrence_period
ranges <- function(d, cols) {
  data.frame(variable = cols,
             minimum = sapply(cols, function(v) min(d[[v]])),
             maximum = sapply(cols, function(v) max(d[[v]])),
             row.names = NULL)
}
variables <- rbind(
  ranges(claims, c("claim_no", "occurrence_period", "occurrence_time",
                   "notidel", "setldel", "claim_size", "no_payment",
                   "report_period", "rep_delay")),
  ranges(trans, c("payment_period", "development_year", "payment_inflated"))
)
variables$variable[variables$variable == "rep_delay"] <- "report_delay"
variables

paid <- trans[, .(paid = sum(payment_inflated)),
              by = .(claim_no, j = development_year)]
settled <- claims$occurrence_time + claims$notidel + claims$setldel
development <- rbindlist(lapply(0:n, function(k) {
  x <- rep(0, nrow(claims))
  p <- paid[j == k]
  x[match(p$claim_no, claims$claim_no)] <- p$paid
  dev <- x - mean(x)
  s <- sd(x)
  data.table(development_year = k,
             open_claims = sum(settled > claims$AY + k),
             mean = mean(x),
             minimum = min(x),
             maximum = max(x),
             standard_deviation = s,
             skewness = mean(dev^3) / s^3,
             kurtosis = mean(dev^4) / s^4,
             share_paying = mean(x > 0))
}))
development

fwrite(variables, file.path(tab_dir, "synthetic_data_variables.csv"))
fwrite(development,
       file.path(tab_dir, "synthetic_data_by_development_year.csv"))
