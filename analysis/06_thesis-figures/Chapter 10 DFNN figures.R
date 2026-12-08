suppressPackageStartupMessages({
  library(data.table)
  library(ggplot2)
})

config_file <- here::here("config.yml")
cfg <- config::get(config = "default", file = config_file)
datasets <- c("baseline", "superimposed_inflation", "longer_reporting_delay")
codings <- lapply(c(dummy = "default", numeric = "numeric_coding"),
                  function(p) {
                    config::get("dfnn", config = p, file = config_file)$coding
                  })
data_dir <- function(path, dataset) {
  here::here(cfg$run_root, cfg$paths[[path]], dataset)
}
fig_dir <- Sys.getenv("CH10_FIG_DIR",
                      here::here(cfg$run_root, cfg$paths$figures, "thesis",
                                 "chapter-10"))

init_cfg <- cfg$dfnn$random_initialisation
init_of <- c(sapply(init_cfg$variants, function(v) "random_initialisation"),
             sapply(cfg$dfnn$cl_initialisation$variants,
                    function(v) "cl_initialisation"))
designs <- sapply(init_cfg$hidden, paste, collapse = "-")
design_lab <- paste0("Hidden layers (",
                     sapply(init_cfg$hidden, paste, collapse = ", "), ")")
optimisers <- init_cfg$optimizers
opt_lab <- c(sgd = "SGD", sgd_momentum = "SGD momentum",
             sgd_nesterov = "SGD Nesterov", adagrad = "Adagrad",
             adadelta = "Adadelta", rmsprop = "RMSprop", adam = "Adam",
             adamw = "AdamW", adamax = "Adamax", nadam = "Nadam")
variants <- c(variant_1 = "Variant 1\n(random start,\n100 epochs)",
              variant_2 = "Variant 2\n(random start,\nearly stopping)",
              variant_3 = "Variant 3\n(chain ladder start,\n100 epochs)",
              variant_4 = "Variant 4\n(chain ladder start,\nearly stopping)")
stopifnot(length(designs) == 3, optimisers %in% names(opt_lab),
          names(variants) %in% names(init_of))
names(design_lab) <- designs

exploded <- 1e6

blue <- "#4472C4"
orange <- "#ED7D31"
green <- "#70AD47"
grid_grey <- "#D9D9D9"
design_colour <- setNames(c(blue, orange, green), designs)
design_shape <- setNames(c(21, 24, 22), designs)
design_size <- setNames(c(1.60, 1.38, 1.75), designs)
design_line <- setNames(c("solid", "52", "11"), designs)
dashed <- "43"

families <- unique(systemfonts::system_fonts()$family)
font_family <- c("Cambria", "Caladea", "serif")
font_family <- font_family[font_family %in% c(families, "serif")][1]
if (font_family != "Cambria") {
  message("Cambria is not installed: the figures use ", font_family)
}
font_pt <- 10
font_small <- 9
line_height <- 0.90
minus <- "\u2212"
thin <- "\u2009"

fig_w <- 16.5
dpi <- 600
left_cm <- 2.65
ylab_cm <- 0.86
right_cm <- 0.20
top_cm <- 0.25
bottom_cm <- 0.10
x_tick_cm <- 1.90
x_label_cm <- 0.45
gap_cm <- 0.28
note_cm <- 0.42
legend_gap_cm <- 0.18
legend_row_cm <- 0.50
legend_rows <- 3
panel_w <- fig_w - left_cm - right_cm

lwd_pt <- function(w) w * 96 / 72 / .pt

num <- function(v, digits = 0) {
  s <- formatC(abs(v), format = "f", digits = digits, big.mark = thin)
  paste0(ifelse(round(v, digits) < 0, minus, ""), s)
}
pct <- function(v, digits = 0) paste0(num(v, digits), "%")
pct_auto <- function(v) {
  digits <- sapply(v, function(x) {
    which(abs(round(x, 0:2) - x) < 1e-9)[1] - 1
  })
  digits[is.na(digits)] <- 2
  mapply(pct, v, digits)
}

theme_ch10 <- function() {
  list(coord_cartesian(clip = "off"), theme_ch10_elements())
}
theme_ch10_elements <- function() {
  theme_bw(base_size = font_pt, base_family = font_family) +
    theme(text = element_text(colour = "black"),
          axis.text = element_text(size = font_pt, colour = "black"),
          axis.text.y = element_text(margin = margin(r = 3)),
          axis.title = element_text(size = font_pt),
          axis.title.x = element_text(vjust = 1, margin = margin()),
          axis.title.y = element_text(vjust = 0, lineheight = line_height,
                                      margin = margin()),
          axis.ticks = element_line(colour = "black", linewidth = lwd_pt(0.6)),
          axis.ticks.length = unit(3, "pt"),
          panel.border = element_rect(colour = "black", fill = NA,
                                      linewidth = lwd_pt(0.6)),
          panel.grid.major.x = element_blank(),
          panel.grid.major.y = element_line(colour = grid_grey,
                                            linewidth = lwd_pt(0.5)),
          panel.grid.minor = element_blank(),
          legend.position = "bottom",
          legend.title = element_blank(),
          legend.text = element_text(size = font_pt,
                                     margin = margin(l = 6, r = 0)),
          legend.key = element_blank(),
          legend.key.width = unit(20, "pt"),
          legend.key.height = unit(legend_row_cm, "cm"),
          legend.key.spacing.x = unit(24, "pt"),
          legend.key.spacing.y = unit(0, "pt"),
          legend.margin = margin(),
          legend.box.margin = margin(),
          legend.box.spacing = unit(legend_gap_cm, "cm"),
          legend.background = element_blank(),
          strip.background = element_blank(),
          strip.clip = "off",
          strip.text = element_text(size = font_pt, vjust = 0,
                                    margin = margin(b = 0.10, unit = "cm")),
          plot.margin = margin(),
          plot.background = element_rect(fill = "white", colour = NA))
}
x_text_45 <- function() {
  theme(axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1,
                                   margin = margin(t = 2)))
}

legend_key <- function(label, shape = NA, fill = NA, colour = "black",
                       size = 1.5, stroke = 0.5, linetype = "blank",
                       linewidth = 0.5) {
  data.frame(label, shape, fill, colour, size, stroke, linetype, linewidth)
}
key_design <- function(k, label = design_lab[[k]]) {
  legend_key(label, shape = design_shape[[k]], fill = design_colour[[k]],
             colour = "white", size = design_size[[k]] + 0.5, stroke = 0.1)
}
key_design_line <- function(k) {
  legend_key(design_lab[[k]], colour = design_colour[[k]],
             linetype = design_line[[k]], linewidth = lwd_pt(1.4))
}
key_design_bar <- function(k) {
  legend_key(design_lab[[k]], colour = design_colour[[k]],
             linetype = "solid", linewidth = 2.6)
}
key_nagging <- function() {
  legend_key("Nagging predictor (10 seeds)", shape = 23, fill = "white",
             size = 2.45, stroke = 0.6)
}
key_line <- function(label, linetype = "solid", colour = "black",
                     linewidth = lwd_pt(0.9)) {
  legend_key(label, colour = colour, linetype = linetype,
             linewidth = linewidth)
}
key_empty <- function(n) legend_key(strrep(" ", n))
legend_layers <- function(keys) {
  keys$label <- factor(keys$label, levels = keys$label)
  none <- data.frame(label = keys$label, x = NA_real_, y = NA_real_)
  list(geom_point(data = none, aes(x = x, y = y, colour = label),
                  na.rm = TRUE),
       geom_line(data = none, aes(x = x, y = y, colour = label),
                 na.rm = TRUE),
       scale_colour_manual(
         values = setNames(keys$colour, keys$label), drop = FALSE,
         guide = guide_legend(nrow = legend_rows, byrow = FALSE,
                              override.aes = list(shape = keys$shape,
                                                  fill = keys$fill,
                                                  size = keys$size,
                                                  stroke = keys$stroke,
                                                  linetype = keys$linetype,
                                                  linewidth = keys$linewidth,
                                                  alpha = 1))
       ))
}

row_text <- function(label, x = NULL, xlim = NULL, line = 1) {
  x <- if (is.null(x)) 0.5 else (x - xlim[1]) / diff(xlim)
  grid::textGrob(label, x = unit(x, "npc"),
                 y = unit(1, "npc") - unit((line - 1) * note_cm, "cm"),
                 vjust = 1,
                 gp = grid::gpar(fontsize = font_pt, fontfamily = font_family,
                                 lineheight = line_height))
}

fixed_table <- function(p, panel_h, x_tick = x_tick_cm, x_label = x_label_cm,
                        rows = list()) {
  g <- ggplotGrob(p)
  col <- function(name) unique(g$layout$l[g$layout$name == name])
  row <- function(name) unique(g$layout$t[g$layout$name == name])
  stopifnot(length(col("panel")) == 1, length(row("guide-box-bottom")) == 1)
  cm <- function(x) unit(x, "cm")
  g$widths <- cm(rep(0, length(g$widths)))
  g$widths[col("ylab-l")] <- cm(ylab_cm)
  g$widths[col("axis-l")] <- cm(left_cm - ylab_cm)
  g$widths[col("panel")] <- cm(panel_w)
  g$widths[length(g$widths)] <- cm(right_cm)
  g$heights <- cm(rep(0, length(g$heights)))
  g$heights[1] <- cm(top_cm)
  g$heights[row("panel")] <- cm(panel_h)
  g$heights[row("axis-b")] <- cm(x_tick)
  g$heights[row("xlab-b")] <- cm(x_label)
  g$heights[row("guide-box-bottom")] <-
    cm(legend_gap_cm + legend_rows * legend_row_cm)
  g$heights[length(g$heights)] <- cm(bottom_cm)
  for (r in rev(rows)) {
    g <- gtable::gtable_add_rows(g, cm(r$height), pos = row(r$after))
    for (k in seq_along(r$grobs)) {
      g <- gtable::gtable_add_grob(g, r$grobs[[k]], t = row(r$after) + 1,
                                   l = col("panel"), clip = "off",
                                   name = paste0("row-", r$after, "-", k))
    }
  }
  attr(g, "h_cm") <- sum(grid::convertHeight(g$heights, "cm",
                                             valueOnly = TRUE))
  g
}

save_figure <- function(make, number) {
  device <- function(file, h_cm) {
    ragg::agg_png(file, width = round(fig_w / 2.54 * dpi),
                  height = floor(h_cm / 2.54 * dpi), units = "px",
                  res = dpi, background = "white")
  }
  scratch <- tempfile(fileext = ".png")
  device(scratch, 10)
  g <- make()
  invisible(dev.off())
  unlink(scratch)
  file <- file.path(fig_dir, paste0("Figure ", number, ".png"))
  device(file, attr(g, "h_cm"))
  grid::grid.draw(g)
  invisible(dev.off())
  file
}

scale_linear <- function() list(name = "linear", fwd = identity, inv = identity)
scale_pseudo_log <- function(sigma = 5) {
  list(name = "pseudo-log",
       fwd = function(y) asinh(y / (2 * sigma)),
       inv = function(t) 2 * sigma * sinh(t))
}
scale_sym_log <- function(lin, decades = 1.7) {
  list(name = "pseudo-log",
       fwd = function(y) {
         ifelse(abs(y) <= lin, y / lin * decades,
                sign(y) * (decades + log10(pmax(abs(y), lin) / lin)))
       },
       inv = function(t) {
         ifelse(abs(t) <= decades, t / decades * lin,
                sign(t) * lin * 10^(abs(t) - decades))
       })
}

ticks_log <- function(lo, hi, start, mantissas) {
  v <- as.vector(outer(mantissas, 10^(floor(log10(start)):7)))
  v <- sort(unique(c(v[v >= start * 0.999], start)))
  sort(c(0, v[v <= hi], -v[-v >= lo]))
}
ticks_prune <- function(ticks, scale, cm_per_unit, min_gap_cm = 0.30) {
  keep <- 0
  for (s in c(1, -1)) {
    last <- 0
    for (t in sort(abs(ticks[ticks * s > 0])) * s) {
      if (abs(scale$fwd(t) - scale$fwd(last)) * cm_per_unit >= min_gap_cm) {
        keep <- c(keep, t)
        last <- t
      }
    }
  }
  sort(keep)
}
ticks_choose <- function(lo, hi, start, scale, cm_per_unit) {
  for (mantissas in list(c(1, 2, 5), 1)) {
    all_ticks <- ticks_log(lo, hi, start, mantissas)
    kept <- ticks_prune(all_ticks, scale, cm_per_unit)
    if (all(setdiff(all_ticks, kept) %in% c(start, -start))) break
  }
  kept
}

bias_axis <- function(scale, values, panel_h, step = NULL, start = NULL,
                      ticks = NULL, pad = 0.04) {
  lo <- min(values)
  hi <- max(values)
  title <- "Reserve bias (% of the true reserve"
  if (scale$name == "linear") {
    span <- hi - lo
    limits <- c(lo - 1.5 * pad * span, hi + 1.5 * pad * span)
    ticks <- seq(step * floor(limits[1] / step), limits[2], by = step)
    ticks <- ticks[ticks >= limits[1]]
    title <- paste0(title, ")")
  } else {
    span <- scale$fwd(hi) - scale$fwd(lo)
    limits <- scale$inv(c(scale$fwd(lo) - pad * span,
                          scale$fwd(hi) + pad * span))
    cm_per_unit <- panel_h / (span * (1 + 2 * pad))
    if (is.null(ticks)) {
      ticks <- ticks_choose(limits[1], limits[2], start, scale, cm_per_unit)
    } else {
      ticks <- ticks_prune(ticks[ticks >= limits[1] & ticks <= limits[2]],
                           scale, cm_per_unit)
    }
    title <- paste0(title, ",\npseudo-logarithmic scale)")
  }
  list(title = title,
       scale = scale_y_continuous(
         transform = scales::new_transform(scale$name, scale$fwd, scale$inv),
         limits = limits, breaks = ticks, labels = pct_auto(ticks),
         expand = c(0, 0)
       ))
}

dfcl <- function(dataset) {
  m <- fread(file.path(data_dir("tables", dataset),
                       "01_distribution-free-chain-ladder", "dfcl_total.csv"))
  list(true = m$true / cfg$datasets[[dataset]]$scale,
       cl_bias = 100 * (m$ibnr / m$true - 1))
}

grid_table <- function(dataset, variant, what, coding = "numeric") {
  file <- file.path(data_dir("tables", dataset), "04_DFNN",
                    codings[[coding]]$out_dir,
                    paste0("dfnn_", init_of[[variant]], "_", what, ".csv"))
  d <- fread(file, colClasses = list(character = "hidden"))
  of_variant <- d$variant == variant
  d <- d[of_variant]
  stopifnot(nrow(d) == c(layers_optimisers = 600, nagging = 60)[[what]],
            d$hidden %in% designs, d$optimizer %in% optimisers)
  d$bias <- 100 * (d$reserve / dfcl(dataset)$true - 1)
  d$shown <- d$diverged == 0 & !is.na(d$bias) & abs(d$bias) <= exploded
  d$hidden <- factor(d$hidden, levels = designs)
  d$optimizer <- factor(d$optimizer, levels = optimisers)
  key <- if (what == "nagging") "block" else "seed"
  d[order(d$optimizer, d$hidden, d[[key]])]
}
runs_of <- function(dataset, variant, coding = "numeric") {
  grid_table(dataset, variant, "layers_optimisers", coding)
}
nagging_of <- function(dataset, variant, coding = "numeric") {
  grid_table(dataset, variant, "nagging", coding)
}

networks_of <- function(dataset, variant, history = FALSE) {
  runs <- runs_of(dataset, variant)
  out <- vector("list", nrow(runs))
  val <- vector("list", nrow(runs))
  for (k in seq_len(nrow(runs))) {
    fits <- readRDS(file.path(data_dir("processed", dataset),
                              paste0(codings$numeric$tag, "_fit_",
                                     runs$run[k], ".rds")))$fits
    out[[k]] <- data.table(run = runs$run[k], hidden = runs$hidden[k],
                           optimizer = runs$optimizer[k], seed = runs$seed[k],
                           j = seq_along(fits),
                           epochs_used = sapply(fits, `[[`, "epochs_used"),
                           loss_vali = sapply(fits, `[[`, "loss_vali"))
    if (history) {
      val[[k]] <- t(sapply(fits, function(fit) fit$history$val_loss))
    }
  }
  list(networks = rbindlist(out), val = do.call(rbind, val))
}

cl_initialisation_validation <- function(dataset) {
  cells <- readRDS(file.path(data_dir("interim", dataset), "dfnn_cells.rds"))
  inputs <- readRDS(file.path(data_dir("interim", dataset),
                              paste0(codings$numeric$tag, "_inputs.rds")))
  n_ay <- cfg$datasets[[dataset]]$n_dev
  cum <- as.matrix(cells[, paste0("cum_", 0:(n_ay - 1)), with = FALSE])
  split <- cfg$dfnn$training$validation_split
  rbindlist(lapply(seq_along(inputs$learn_rows), function(j) {
    r <- inputs$learn_rows[[j]]
    train <- seq_len(floor(length(r) * (1 - split)))
    f_start <- sum(cum[r[train], j + 1]) / sum(cum[r[train], j])
    vali <- r[-train]
    data.table(j = j, n_vali = length(vali),
               loss_vali = sum((cum[vali, j + 1] - f_start * cum[vali, j])^2 /
                                 cum[vali, j]))
  }))
}

strip_offsets <- function(n, width) {
  if (n <= 1) return(rep(0, n))
  coprime <- function(a, b) {
    while (b > 0) {
      r <- a %% b
      a <- b
      b <- r
    }
    a == 1
  }
  step <- seq_len(n)[seq_len(n) > 0.37 * n & sapply(seq_len(n), coprime, n)][1]
  seq(-width, width, length.out = n)[(seq_len(n) * step) %% n + 1]
}

run_points <- function(d, y = "bias") {
  d <- data.frame(x = d$x, y = d[[y]],
                  shape = design_shape[as.character(d$hidden)],
                  fill = design_colour[as.character(d$hidden)],
                  size = design_size[as.character(d$hidden)])
  list(geom_point(data = d, aes(x = x, y = y, shape = shape, fill = fill,
                                size = size),
                  colour = "white", stroke = 0.1, alpha = 0.92),
       scale_shape_identity(), scale_fill_identity(), scale_size_identity())
}
nagging_points <- function(d) {
  geom_point(data = d, aes(x = x, y = bias), shape = 23, fill = "white",
             colour = "black", size = 2.3, stroke = 0.6)
}
reference_lines <- function(cl_bias) {
  list(geom_hline(yintercept = 0, colour = "black", linewidth = lwd_pt(0.9)),
       geom_hline(yintercept = cl_bias, colour = "black",
                  linewidth = lwd_pt(0.9), linetype = dashed))
}
cl_label <- function(cl_bias) {
  paste0("Distribution-free chain ladder (", pct(cl_bias, 1), ")")
}
optimiser_axis <- function() {
  scale_x_continuous(breaks = seq_along(optimisers),
                     labels = opt_lab[optimisers],
                     limits = c(0.4, length(optimisers) + 0.6),
                     expand = c(0, 0))
}

not_shown_note <- function(runs, nagging, layers) {
  diverged <- runs[runs$diverged > 0]
  blown <- runs[runs$diverged == 0 & !runs$shown]
  n_nag <- sum(!nagging$shown)
  word <- function(n) {
    if (n <= 9) c("one", "two", "three", "four", "five", "six", "seven",
                  "eight", "nine")[n] else as.character(n)
  }
  where <- function(run) {
    paste0(opt_lab[[as.character(run$optimizer)]],
           if (length(layers) > 1) {
             paste0(", ", sub("^H", "h",
                              design_lab[[as.character(run$hidden)]]))
           })
  }
  if (nrow(diverged) + nrow(blown) == 0) {
    return("No run had a diverged network.")
  }
  tail <- if (n_nag == 1) {
    "and the nagging predictor that includes it."
  } else {
    paste("and the", word(n_nag), "nagging predictors that include",
          if (nrow(diverged) + nrow(blown) == 2) "them." else "such a run.")
  }
  if (nrow(diverged) == 1 && nrow(blown) == 1 &&
        where(diverged) == where(blown)) {
    return(c(paste("Not shown: one run with a diverged network and one run",
                   "with an exploded reserve"),
             paste0("(both ", where(diverged),
                    ") and their two nagging predictors.")))
  }
  stopifnot(nrow(blown) == 0)
  if (nrow(diverged) == 1) {
    return(c(paste0("Not shown: one run with a diverged network (",
                    where(diverged), ")"), tail))
  }
  by_opt <- table(droplevels(diverged$optimizer))
  c(paste0("Not shown: ", nrow(diverged), " runs with a diverged network (",
           paste(opt_lab[names(by_opt)], by_opt, collapse = ", "), ")"),
    tail)
}

bias_figure <- function(dataset, variant, scale, layers = designs,
                        coding = "numeric", panel_h = 6.6, step = NULL,
                        start = NULL, ticks = NULL, same_axis_as = NULL) {
  of_layers <- function(d) d[d$hidden %in% layers]
  shown <- function(d) d[d$hidden %in% layers & d$shown]
  runs <- of_layers(runs_of(dataset, variant, coding))
  nagging <- of_layers(nagging_of(dataset, variant, coding))
  cl_bias <- dfcl(dataset)$cl_bias
  single <- length(layers) == 1
  offset <- setNames(if (single) 0 else c(-0.27, 0, 0.27), layers)
  strip <- function(d) as.integer(d$optimizer) + offset[as.character(d$hidden)]
  r <- shown(runs)
  r$x <- strip(r) + ave(r$bias, r$optimizer, r$hidden, FUN = function(b) {
    strip_offsets(length(b), if (single) 0.26 else 0.085)
  })
  n <- shown(nagging)
  n$x <- strip(n) + ave(n$bias, n$optimizer, n$hidden, FUN = function(b) {
    if (length(b) == 2) c(-1, 1) * (if (single) 0.09 else 0.055) else 0
  })
  values <- c(r$bias, n$bias, 0, cl_bias)
  for (other in same_axis_as) {
    values <- c(values, shown(runs_of(dataset, variant, other))$bias,
                shown(nagging_of(dataset, variant, other))$bias)
  }
  axis <- bias_axis(scale, values, panel_h, step, start, ticks)
  keys <- rbind(
    if (single) {
      rbind(key_design(layers, "Single network (one seed)"), key_empty(1),
            key_empty(2))
    } else {
      do.call(rbind, lapply(layers, key_design))
    },
    key_nagging(), key_line("True reserve (0%)"),
    key_line(cl_label(cl_bias), dashed)
  )
  note <- not_shown_note(runs, nagging, layers)
  p <- ggplot() + reference_lines(cl_bias) + run_points(r) +
    nagging_points(n) + legend_layers(keys) + optimiser_axis() + axis$scale +
    labs(x = "Optimiser", y = axis$title) + theme_ch10() + x_text_45()
  fixed_table(p, panel_h, rows = list(
    list(height = gap_cm, after = "xlab-b"),
    list(height = length(note) * note_cm, after = "xlab-b",
         grobs = lapply(seq_along(note), function(i) {
           row_text(note[i], line = i)
         }))
  ))
}

closest_optimiser <- function(nagging, design) {
  n <- nagging[nagging$hidden == design]
  distance <- tapply(ifelse(n$shown, abs(n$bias), Inf), n$optimizer, mean)
  names(which.min(distance))
}

overall_figure <- function(dataset, scale, panel_h = 6.6, start = 5) {
  cl_bias <- dfcl(dataset)$cl_bias
  offset <- setNames(c(-0.27, 0, 0.27), designs)
  r <- list()
  n <- list()
  for (g in seq_along(variants)) {
    runs <- runs_of(dataset, names(variants)[g])
    nagging <- nagging_of(dataset, names(variants)[g])
    for (k in designs) {
      o <- closest_optimiser(nagging, k)
      rr <- runs[runs$hidden == k & runs$optimizer == o & runs$shown]
      nn <- nagging[nagging$hidden == k & nagging$optimizer == o &
                      nagging$shown]
      stopifnot(nrow(rr) == 20, nrow(nn) == 2)
      rr$x <- g + offset[[k]] + strip_offsets(nrow(rr), 0.075)
      nn$x <- g + offset[[k]] + c(-0.05, 0.05)
      rr$strip <- nn$strip <- g + offset[[k]]
      r[[length(r) + 1]] <- rr
      n[[length(n) + 1]] <- nn
    }
  }
  r <- rbindlist(r)
  n <- rbindlist(n)
  strips <- unique(r[, c("strip", "optimizer")])
  xlim <- c(0.45, length(variants) + 0.55)
  axis <- bias_axis(scale, c(r$bias, n$bias, 0, cl_bias), panel_h,
                    start = start)
  keys <- rbind(do.call(rbind, lapply(designs, key_design)), key_nagging(),
                key_line("True reserve (0%)"),
                key_line(cl_label(cl_bias), dashed))
  p <- ggplot() +
    geom_vline(xintercept = seq_along(variants)[-1] - 0.5,
               colour = grid_grey, linewidth = lwd_pt(0.5)) +
    reference_lines(cl_bias) + run_points(r) + nagging_points(n) +
    legend_layers(keys) +
    scale_x_continuous(breaks = strips$strip,
                       labels = opt_lab[as.character(strips$optimizer)],
                       limits = xlim, expand = c(0, 0)) +
    axis$scale + labs(x = "DFNN variant", y = axis$title) + theme_ch10() +
    x_text_45()
  fixed_table(p, panel_h, x_tick = 2.25, rows = list(
    list(height = 1.38, after = "axis-b",
         grobs = lapply(seq_along(variants), function(g) {
           row_text(variants[[g]], x = g + 0.05, xlim = xlim)
         })),
    list(height = gap_cm - legend_gap_cm, after = "xlab-b")
  ))
}

run_time_figure <- function(dataset, variant, panel_h = 5.2) {
  r <- runs_of(dataset, variant)
  offset <- setNames(c(-0.27, 0, 0.27), designs)
  r$x <- as.integer(r$optimizer) + offset[as.character(r$hidden)] +
    ave(r$run_time, r$optimizer, r$hidden, FUN = function(s) {
      strip_offsets(length(s), 0.085)
    })
  med <- r[, list(run_time = median(run_time)), by = "optimizer"]
  med$x <- as.integer(med$optimizer)
  lo <- min(r$run_time)
  hi <- max(r$run_time)
  from_zero <- lo < 0.45 * hi
  step <- c(5, 10, 20, 50, 100, 200, 500)
  step <- step[(hi - if (from_zero) 0 else lo) / step <= 7.5][1]
  y0 <- if (from_zero) 0 else step * floor(lo / step)
  y1 <- step * ceiling(hi / step)
  if (y0 > 0 && lo - y0 < 0.03 * (y1 - y0)) y0 <- y0 - step
  if (y1 - hi < 0.03 * (y1 - y0)) y1 <- y1 + step
  keys <- rbind(do.call(rbind, lapply(designs, key_design)),
                key_line("Median of the 60 runs", linewidth = lwd_pt(2)))
  note <- c(paste("Wall-clock seconds of the epochs, validation included,",
                  "on one virtual machine"),
            "with 12 processors running 12 R sessions at once.")
  p <- ggplot() + run_points(r, "run_time") +
    geom_segment(data = med, aes(x = x - 0.42, xend = x + 0.42, y = run_time,
                                 yend = run_time),
                 colour = "black", linewidth = lwd_pt(2), lineend = "butt") +
    legend_layers(keys) + optimiser_axis() +
    scale_y_continuous(limits = c(y0, y1), breaks = seq(y0, y1, by = step),
                       labels = num, expand = c(0, 0)) +
    labs(x = "Optimiser", y = "Run time of the 19 networks\n(seconds)") +
    theme_ch10() + x_text_45()
  fixed_table(p, panel_h, rows = list(
    list(height = gap_cm, after = "xlab-b"),
    list(height = length(note) * note_cm, after = "xlab-b",
         grobs = lapply(seq_along(note), function(i) {
           row_text(note[i], line = i)
         }))
  ))
}

validation_figure <- function(dataset, panel_h = 3.55) {
  units <- cfg$datasets[[dataset]]$scale
  start <- cl_initialisation_validation(dataset)
  fits <- networks_of(dataset, "variant_3", history = TRUE)
  nets <- fits$networks
  total <- rowsum(fits$val * start$n_vali[nets$j], nets$run, reorder = FALSE)
  kept <- rowsum(nets$loss_vali, nets$run, reorder = FALSE) / units
  stopifnot(abs(total[, ncol(total)] / kept - 1) < 1e-4)
  rel <- 100 * (total / (sum(start$loss_vali) / units) - 1)
  rel <- cbind(0, rel)
  runs <- unique(nets[, c("run", "hidden", "optimizer")])
  stopifnot(runs$run == rownames(rel))
  path <- rbindlist(lapply(split(seq_len(nrow(runs)),
                                 list(runs$hidden, runs$optimizer)),
                           function(k) {
                             data.table(hidden = runs$hidden[k[1]],
                                        optimizer = runs$optimizer[k[1]],
                                        epoch = seq_len(ncol(rel)) - 1,
                                        median = apply(rel[k, ], 2, median),
                                        min = apply(rel[k, ], 2, min),
                                        max = apply(rel[k, ], 2, max))
                           }))
  path$panel <- factor(opt_lab[as.character(path$optimizer)],
                       levels = opt_lab[optimisers])
  tick_step <- function(limits) {
    step <- c(0.05, 0.1, 0.2, 0.5, 1, 2, 5, 10, 20)
    step[diff(limits) / step <= 4.2][1]
  }
  breaks <- function(limits) {
    step <- tick_step(limits)
    lo <- limits[1] - 0.05 * diff(limits)
    hi <- limits[2] + 0.05 * diff(limits)
    seq(step * ceiling(lo / step), hi, by = step)
  }
  labels <- function(b) {
    step <- min(diff(b[!is.na(b)]))
    b[!is.na(b) & abs(b) < 1e-12] <- 0
    pct(b, if (step < 0.099) 2 else if (step < 0.99) 1 else 0)
  }
  keys <- rbind(do.call(rbind, lapply(designs, key_design_line)),
                key_line("Median of the 20 seeds", colour = "#7F7F7F",
                         linewidth = lwd_pt(1.4)),
                key_line("Range of the 20 seeds", colour = "#D9D9D9",
                         linewidth = 2.6),
                key_line(paste0("Chain ladder start (",
                                num(sum(start$loss_vali) / units, 1),
                                " million)"), dashed))
  p <- ggplot(path, aes(x = epoch))
  for (k in designs) {
    p <- p + geom_ribbon(data = path[path$hidden == k],
                         aes(ymin = min, ymax = max),
                         fill = design_colour[[k]], alpha = 0.16)
  }
  for (k in designs) {
    p <- p + geom_line(data = path[path$hidden == k], aes(y = median),
                       colour = design_colour[[k]], linewidth = lwd_pt(1.3),
                       linetype = design_line[[k]])
  }
  p <- p +
    geom_hline(yintercept = 0, colour = "black", linewidth = lwd_pt(0.9),
               linetype = dashed) +
    legend_layers(keys) +
    facet_wrap(~panel, nrow = 2, scales = "free_y", axes = "all_x",
               axis.labels = "all_y") +
    scale_x_continuous(limits = c(-3, 103), breaks = c(0, 50, 100),
                       expand = c(0, 0)) +
    scale_y_continuous(breaks = breaks, labels = labels,
                       expand = expansion(mult = 0.05)) +
    labs(x = NULL, y = "Validation loss above the chain ladder start (%)") +
    theme_ch10() +
    theme(axis.text = element_text(size = font_small),
          axis.text.y = element_text(margin = margin(r = 1.5)),
          legend.key.width = unit(24, "pt"))
  g <- ggplotGrob(p)
  lay <- g$layout
  at <- function(pattern, side) {
    sort(unique(lay[[side]][grepl(pattern, lay$name)]))
  }
  cm <- function(x) unit(x, "cm")
  n_col <- length(at("^panel", "l"))
  label_cm <- 1.22
  right <- 0.32
  width <- (fig_w - left_cm - (n_col - 1) * label_cm - right) / n_col
  g$widths <- cm(rep(0, length(g$widths)))
  g$widths[at("^ylab-l", "l")] <- cm(ylab_cm)
  g$widths[at("^axis-l", "l")] <- cm(c(left_cm - ylab_cm,
                                       rep(label_cm, n_col - 1)))
  g$widths[at("^panel", "l")] <- cm(width)
  g$widths[length(g$widths)] <- cm(right)
  x_tick <- 0.50
  g$heights <- cm(rep(0, length(g$heights)))
  g$heights[1] <- cm(top_cm)
  g$heights[at("^strip-t", "t")] <- cm(0.50)
  g$heights[at("^panel", "t")] <- cm(panel_h)
  g$heights[at("^axis-b", "t")] <- cm(c(0.30, x_tick))
  g$heights[at("^xlab-b", "t")] <- cm(x_label_cm)
  for (l in at("^panel", "l")) {
    g <- gtable::gtable_add_grob(g, row_text("Epoch"),
                                 t = at("^xlab-b", "t"), l = l, clip = "off",
                                 name = paste0("epoch-", l))
  }
  g$heights[at("^guide-box-bottom", "t")] <-
    cm(gap_cm + legend_rows * legend_row_cm)
  g$heights[length(g$heights)] <- cm(bottom_cm)
  attr(g, "h_cm") <- sum(grid::convertHeight(g$heights, "cm",
                                             valueOnly = TRUE))
  g
}

return_figure <- function(dataset, panel_h = 5.6) {
  nets <- networks_of(dataset, "variant_4")$networks
  share <- nets[, list(share = 100 * mean(epochs_used == 0)),
                by = c("hidden", "j")]
  width <- 0.27
  offset <- setNames(c(-width, 0, width), designs)
  share$x <- share$j + offset[as.character(share$hidden)]
  share$fill <- design_colour[as.character(share$hidden)]
  keys <- do.call(rbind, lapply(designs, key_design_bar))
  n_dev <- max(share$j)
  p <- ggplot() +
    geom_col(data = share, aes(x = x, y = share, fill = fill), width = width) +
    scale_fill_identity() + legend_layers(keys) +
    scale_x_continuous(limits = c(0.4, n_dev + 0.6), breaks = seq_len(n_dev),
                       expand = c(0, 0)) +
    scale_y_continuous(limits = c(0, 104), breaks = seq(0, 100, by = 20),
                       labels = pct, expand = c(0, 0)) +
    labs(x = expression("Development period " * italic(j) *
                          " of the neural network"),
         y = paste0("Runs that return to the chain ladder\nfactor (% of ",
                    length(optimisers), " optimisers \u00d7 20 seeds)")) +
    theme_ch10()
  fixed_table(p, panel_h, x_tick = 0.72, rows = list(
    list(height = gap_cm - legend_gap_cm, after = "xlab-b")
  ))
}

pseudo_log <- scale_pseudo_log(sigma = 5)
figures <- list(
  "10.1" = function() overall_figure("baseline", pseudo_log),
  "10.2" = function() {
    bias_figure("baseline", "variant_1", pseudo_log, layers = designs[1],
                start = 20, same_axis_as = "dummy", panel_h = 7.2)
  },
  "10.3" = function() {
    bias_figure("baseline", "variant_1", pseudo_log, layers = designs[1],
                coding = "dummy", start = 20, same_axis_as = "numeric",
                panel_h = 7.2)
  },
  "10.4" = function() {
    bias_figure("baseline", "variant_1", pseudo_log, start = 20)
  },
  "10.5" = function() run_time_figure("baseline", "variant_1"),
  "10.6" = function() {
    bias_figure("baseline", "variant_2", pseudo_log, start = 20)
  },
  "10.7" = function() run_time_figure("baseline", "variant_2"),
  "10.8" = function() {
    bias_figure("baseline", "variant_3", scale_sym_log(2), start = 1)
  },
  "10.9" = function() run_time_figure("baseline", "variant_3"),
  "10.10" = function() validation_figure("baseline"),
  "10.11" = function() {
    bias_figure("baseline", "variant_4", scale_linear(), step = 2)
  },
  "10.12" = function() run_time_figure("baseline", "variant_4"),
  "10.13" = function() return_figure("baseline"),
  "10.14" = function() overall_figure("superimposed_inflation", pseudo_log),
  "10.15" = function() {
    bias_figure("superimposed_inflation", "variant_1", pseudo_log, start = 20)
  },
  "10.16" = function() {
    bias_figure("superimposed_inflation", "variant_2", pseudo_log, start = 20)
  },
  "10.17" = function() run_time_figure("superimposed_inflation", "variant_2"),
  "10.18" = function() {
    bias_figure("superimposed_inflation", "variant_3", scale_sym_log(2),
                start = 1)
  },
  "10.19" = function() run_time_figure("superimposed_inflation", "variant_3"),
  "10.20" = function() {
    bias_figure("superimposed_inflation", "variant_4", scale_sym_log(2),
                start = 1)
  },
  "10.21" = function() run_time_figure("superimposed_inflation", "variant_4"),
  "10.22" = function() return_figure("superimposed_inflation"),
  "10.23" = function() overall_figure("longer_reporting_delay", pseudo_log),
  "10.24" = function() {
    bias_figure("longer_reporting_delay", "variant_1", pseudo_log, start = 20)
  },
  "10.25" = function() {
    bias_figure("longer_reporting_delay", "variant_2", pseudo_log, start = 20)
  },
  "10.26" = function() run_time_figure("longer_reporting_delay", "variant_2"),
  "10.27" = function() {
    bias_figure("longer_reporting_delay", "variant_3", scale_sym_log(10),
                ticks = c(-20, seq(-10, 10, by = 2), 20))
  },
  "10.28" = function() run_time_figure("longer_reporting_delay", "variant_3"),
  "10.29" = function() {
    bias_figure("longer_reporting_delay", "variant_4", scale_linear(), step = 2)
  },
  "10.30" = function() run_time_figure("longer_reporting_delay", "variant_4"),
  "10.31" = function() return_figure("longer_reporting_delay")
)

chosen <- commandArgs(trailingOnly = TRUE)
if (length(chosen) == 0) chosen <- names(figures)
stopifnot("unknown figure number" = chosen %in% names(figures),
          "no saved tables: RUN_ROOT is the folder with output/" =
            dir.exists(data_dir("tables", datasets)))
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
for (number in chosen) {
  file <- save_figure(figures[[number]], number)
  cat("Figure", number, "->", file, "\n")
}
