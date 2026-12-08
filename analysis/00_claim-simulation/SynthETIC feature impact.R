source(here::here("analysis", "00_setup.R"))
tab_dir <- file.path(paths$tables, "00_claim-simulation/feature-impact")
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

n <- cfg$data$n_dev
ref <- c("Y", "2", "30-50", "Passenger", "N")

data_dir <- file.path(paths$raw, cfg$data$dir)
port <- synthetic_portfolio(data_dir, n)
claims <- port$claims
features <- port$features
names(ref) <- features
freq_rel <- fread(file.path(data_dir, "covariates_freq_relativities.csv"))
sev_rel <- fread(file.path(data_dir, "covariates_sev_relativities.csv"))
delay_mult <- fread(file.path(data_dir, "delay_multipliers.csv"))
delay_mult$rationale <- gsub("\\s+", " ", delay_mult$rationale)
x <- claims[, features, with = FALSE]

grid <- expand.grid(lapply(x, levels))
grid$p <- combo_relativity(grid, freq_rel)
grid$p <- grid$p / sum(grid$p)
claims$sev_design <- combo_relativity(claims, sev_rel)
rescale <- sum(claims$claim_size_raw) /
  sum(claims$claim_size_raw * claims$sev_design)
stopifnot(max(abs(claims$claim_size / (claims$claim_size_raw *
                                         claims$sev_design * rescale) -
                    1)) < 1e-9)
round(c("rescaling constant" = rescale,
        "combinations with p > 0" = sum(grid$p > 0)), 4)

design <- rbindlist(lapply(features, function(v) {
  own_freq <- freq_rel[factor_i == v & factor_j == v]
  own_sev <- sev_rel[factor_i == v & factor_j == v]
  lev <- levels(x[[v]])
  data.table(feature = v,
             level = lev,
             design_prob = as.vector(tapply(grid$p, grid[[v]], sum)),
             freq_relativity = own_freq$relativity[match(lev,
                                                         own_freq$level_ik)],
             sev_relativity = own_sev$relativity[match(lev,
                                                       own_sev$level_ik)])
}))
design$reference <- design$level == ref[design$feature]
design$sev_vs_reference <- design$sev_relativity /
  design$sev_relativity[design$reference][match(design$feature, features)]
m <- match(paste(design$feature, design$level),
           paste(delay_mult$factor, delay_mult$level))
design$notidel_mult <- delay_mult$notidel_mult[m]
design$setldel_mult <- delay_mult$setldel_mult[m]
design$rationale <- delay_mult$rationale[m]
design[, !"rationale"]

n_claims <- nrow(claims)
n_level <- sapply(seq_len(nrow(design)), function(k) {
  sum(claims[[design$feature[k]]] == design$level[k])
})
mix <- data.frame(feature = design$feature,
                  level = design$level,
                  n = n_level,
                  share_pct = 100 * n_level / n_claims,
                  design_pct = 100 * design$design_prob,
                  z = (n_level - n_claims * design$design_prob) /
                    sqrt(n_claims * design$design_prob *
                           (1 - design$design_prob)))
cbind(mix[, 1:3], round(mix[, 4:6], 3))

fwrite(design, file.path(tab_dir, "synthetic_features_t01_design.csv"))
fwrite(mix, file.path(tab_dir, "synthetic_features_t03_mix.csv"))
