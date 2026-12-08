suppressPackageStartupMessages({
  library(data.table)
  library(ggplot2)
})

config_file <- here::here("config.yml")
cfg <- config::get(config = "default", file = config_file)
datasets <- c("baseline", "superimposed_inflation", "longer_reporting_delay")
data_dir <- function(path, dataset) {
  here::here(cfg$run_root, cfg$paths[[path]], dataset)
}
fig_dir <- Sys.getenv("CH12_FIG_DIR",
                      here::here(cfg$run_root, cfg$paths$figures, "thesis",
                                 "chapter-12"))

variants <- c(claim_level_split_refit = "Claim-level split, refit",
              rolling_origin_refit = "Rolling origin, refit",
              rolling_origin_partition = "Rolling origin, partition")
rules <- c(fixed = "Fixed rule", moving_average = "Moving average rule",
           patience = "Patience rule")
established <- list(hidden = paste(cfg$bccnn$model$hidden, collapse = "-"),
                    activation = cfg$bccnn$model$activation,
                    dropout = cfg$bccnn$model$dropout,
                    optimizer = cfg$bccnn$training$optimizer,
                    batch_size = "full")
bccnn_seeds <- cfg$bccnn$grid$seeds

dfnn_dir <- config::get("dfnn", config = "numeric_coding",
                        file = config_file)$coding$out_dir
init_cfg <- cfg$dfnn$random_initialisation
designs <- sapply(init_cfg$hidden, paste, collapse = "-")
design_lab <- paste0("(", sapply(init_cfg$hidden, paste, collapse = ", "),
                     ")")
optimisers <- init_cfg$optimizers
opt_lab <- c(sgd = "SGD", sgd_momentum = "SGD momentum",
             sgd_nesterov = "SGD Nesterov", adagrad = "Adagrad",
             adadelta = "Adadelta", rmsprop = "RMSprop", adam = "Adam",
             adamw = "AdamW", adamax = "Adamax", nadam = "Nadam")
dfnn_variant <- "variant_4"
dfnn_seeds <- init_cfg$seeds
dfnn_nagging <- init_cfg$nagging
stopifnot(length(variants) == 3, length(designs) == 3,
          names(rules) %in% unlist(cfg$bccnn$stopping$rules),
          optimisers %in% names(opt_lab),
          dfnn_variant %in% unlist(cfg$dfnn$cl_initialisation$variants))

blue <- "#4472C4"
orange <- "#ED7D31"
green <- "#70AD47"
grid_grey <- "#D9D9D9"
mark_grey <- "#7F7F7F"
series_colour <- c(blue, orange, green)
series_shape <- c(21, 24, 22)
series_size <- c(1.60, 1.38, 1.75)
dashed <- "43"

families <- unique(systemfonts::system_fonts()$family)
font_family <- c("Cambria", "Caladea", "serif")
font_family <- font_family[font_family %in% c(families, "serif")][1]
if (font_family != "Cambria") {
  message("Cambria is not installed: the figures use ", font_family)
}
font_pt <- 10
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
x_label_cm <- 0.45
gap_cm <- 0.28
note_cm <- 0.42
legend_gap_cm <- 0.18
legend_row_cm <- 0.50
legend_rows <- 3
panel_w <- fig_w - left_cm - right_cm

cm <- function(x) unit(x, "cm")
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

theme_ch12 <- function() {
  list(coord_cartesian(clip = "off"), theme_ch12_elements())
}
theme_ch12_elements <- function() {
  theme_bw(base_size = font_pt, base_family = font_family) +
    theme(text = element_text(colour = "black"),
          axis.text = element_text(size = font_pt, colour = "black"),
          axis.text.y = element_text(margin = margin(r = 3)),
          axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1,
                                     lineheight = line_height,
                                     margin = margin(t = 2)),
          axis.title = element_blank(),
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
          legend.box.spacing = unit(0, "pt"),
          legend.background = element_blank(),
          plot.margin = margin(),
          plot.background = element_blank())
}

legend_key <- function(label, shape = NA, fill = NA, colour = "black",
                       size = 1.5, stroke = 0.5, linetype = "blank",
                       linewidth = 0.5) {
  data.frame(label, shape, fill, colour, size, stroke, linetype, linewidth)
}
key_line <- function(label, linetype = "solid") {
  legend_key(label, linetype = linetype, linewidth = lwd_pt(0.9))
}
key_empty <- function(n) legend_key(strrep(" ", n))
legend_layers <- function(keys, rows) {
  keys$label <- factor(keys$label, levels = keys$label)
  none <- data.frame(label = keys$label, x = NA_real_, y = NA_real_)
  list(geom_point(data = none, aes(x = x, y = y, colour = label),
                  na.rm = TRUE),
       geom_line(data = none, aes(x = x, y = y, colour = label),
                 na.rm = TRUE),
       scale_colour_manual(
         values = setNames(keys$colour, keys$label), drop = FALSE,
         guide = guide_legend(nrow = rows, byrow = FALSE,
                              override.aes = list(shape = keys$shape,
                                                  fill = keys$fill,
                                                  size = keys$size,
                                                  stroke = keys$stroke,
                                                  linetype = keys$linetype,
                                                  linewidth = keys$linewidth,
                                                  alpha = 1))
       ))
}
legend_table <- function(keys, rows) {
  g <- ggplotGrob(ggplot() + legend_layers(keys, rows) + theme_ch12())
  box <- g$grobs[[which(g$layout$name == "guide-box-bottom")]]
  list(grob = box,
       w = sum(grid::convertWidth(box$widths, "cm", valueOnly = TRUE)),
       h = sum(grid::convertHeight(box$heights, "cm", valueOnly = TRUE)))
}

place <- function(grob, x, y, w, h) {
  grid::gTree(children = grid::gList(grob),
              vp = grid::viewport(x = cm(x), y = unit(1, "npc") - cm(y),
                                  width = cm(w), height = cm(h),
                                  just = c("left", "top")))
}
text_at <- function(label, x, y, turned = FALSE) {
  grid::textGrob(label, x = cm(x), y = unit(1, "npc") - cm(y),
                 hjust = 0.5, vjust = if (turned) 0 else 1,
                 rot = if (turned) 90 else 0,
                 gp = grid::gpar(fontsize = font_pt, fontfamily = font_family,
                                 lineheight = line_height))
}
text_width <- function(label) {
  grid::convertWidth(grid::grobWidth(text_at(label, 0, 0)), "cm",
                     valueOnly = TRUE)
}
wrap_text <- function(sentence, width) {
  words <- strsplit(sentence, " ", fixed = TRUE)[[1]]
  lines <- words[1]
  for (word in words[-1]) {
    longer <- paste(lines[length(lines)], word)
    if (text_width(longer) <= width) {
      lines[length(lines)] <- longer
    } else {
      lines <- c(lines, word)
    }
  }
  lines
}
note_lines <- function(sentences, width = panel_w) {
  unlist(lapply(sentences, function(sentence) {
    lines <- wrap_text(sentence, width)
    for (narrower in seq(width, 0.5 * width, by = -0.25)) {
      again <- wrap_text(sentence, narrower)
      if (length(again) > length(lines)) break
      lines <- again
    }
    lines
  }))
}

compose <- function(p, panel_h, names_cm, y_title, groups, groups_x,
                    groups_cm, x_title, notes, keys) {
  g <- ggplotGrob(p)
  col <- function(name) unique(g$layout$l[g$layout$name == name])
  row <- function(name) unique(g$layout$t[g$layout$name == name])
  stopifnot(length(col("panel")) == 1, length(row("panel")) == 1)
  g$widths <- cm(rep(0, length(g$widths)))
  g$widths[col("axis-l")] <- cm(left_cm - ylab_cm)
  g$widths[col("panel")] <- cm(panel_w)
  g$heights <- cm(rep(0, length(g$heights)))
  g$heights[row("panel")] <- cm(panel_h)
  g$heights[row("axis-b")] <- cm(names_cm)
  centre <- left_cm + panel_w / 2
  fits <- function(width, at = centre) {
    at - width / 2 >= 0.03 && at + width / 2 <= fig_w - 0.03
  }
  y <- top_cm
  parts <- list(place(g, ylab_cm, y, left_cm - ylab_cm + panel_w,
                      panel_h + names_cm),
                text_at(y_title, ylab_cm, y + panel_h / 2, turned = TRUE))
  y <- y + panel_h + names_cm
  for (k in seq_along(groups)) {
    widest <- max(sapply(strsplit(groups[k], "\n")[[1]], text_width))
    stopifnot("the label of a group is too wide" = fits(widest, groups_x[k]))
    parts <- c(parts, list(text_at(groups[k], groups_x[k], y)))
  }
  y <- y + groups_cm
  parts <- c(parts, list(text_at(x_title, centre, y)))
  y <- y + x_label_cm + gap_cm
  stopifnot("a line of the note is too wide" =
              all(sapply(notes, function(line) fits(text_width(line)))))
  for (line in notes) {
    parts <- c(parts, list(text_at(line, centre, y)))
    y <- y + note_cm
  }
  y <- y + legend_gap_cm
  legend <- legend_table(keys, legend_rows)
  stopifnot("the legend is too wide" = fits(legend$w))
  parts <- c(parts, list(place(legend$grob, centre - legend$w / 2, y,
                               legend$w, legend$h)))
  drawing <- grid::gTree(children = do.call(grid::gList, parts))
  attr(drawing, "h_cm") <- y + legend$h + bottom_cm
  drawing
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

bccnn_table <- function(dataset, name, ...) {
  fread(file.path(data_dir("tables", dataset), "03_bCCNN",
                  paste0("bccnn_", name, ".csv")), ...)
}
quantity <- function(d, name) {
  value <- d$value[d$quantity == name]
  stopifnot(length(value) == 1)
  value
}

chain_ladder <- function(dataset) {
  m <- fread(file.path(data_dir("tables", dataset),
                       "01_distribution-free-chain-ladder", "dfcl_total.csv"))
  true <- m$true / cfg$datasets[[dataset]]$scale
  bias <- 100 * (m$ibnr / m$true - 1)
  results <- bccnn_table(dataset, paste0(names(variants)[1], "_results"))
  stopifnot(abs(quantity(results, "true reserves") / true - 1) < 1e-8,
            abs(quantity(results, "bias CL (%)") - bias) < 1e-6)
  list(true = true, bias = bias)
}

bccnn_single <- function(dataset) {
  bias <- sapply(names(variants), function(v) {
    quantity(bccnn_table(dataset, paste0(v, "_results")), "bias bCCNN (%)")
  })
  final <- bccnn_table(dataset, "tuning_final")
  chosen <- final[final$model == "chosen"]
  stopifnot(nrow(chosen) == 1)
  list(variants = bias,
       chosen = 100 * (chosen$reserves / chosen$true_reserves - 1))
}

bccnn_established <- function(dataset) {
  of_network <- function(d) {
    d <- d[d$hidden == established$hidden &
             d$activation == established$activation &
             d$dropout == established$dropout &
             d$optimizer == established$optimizer &
             d$batch_size == established$batch_size & d$rule %in% names(rules)]
    d$rule <- factor(d$rule, levels = names(rules))
    d
  }
  classes <- list(character = c("hidden", "batch_size"))
  runs <- of_network(bccnn_table(dataset, "grid_runs", colClasses = classes))
  nagging <- bccnn_table(dataset, "grid_nagging", colClasses = classes)
  nagging <- of_network(nagging[nagging$networks == bccnn_seeds])
  stopifnot(nrow(runs) == length(rules) * bccnn_seeds,
            nrow(nagging) == length(rules), is.finite(runs$bias_pct),
            is.finite(nagging$bias_pct))
  list(runs = runs[order(runs$rule, runs$seed)], nagging = nagging)
}

dfnn_table <- function(dataset, what) {
  file <- file.path(data_dir("tables", dataset), "04_DFNN", dfnn_dir,
                    paste0("dfnn_cl_initialisation_", what, ".csv"))
  d <- fread(file, colClasses = list(character = "hidden"))
  of_variant <- d$variant == dfnn_variant
  d <- d[of_variant]
  n_cells <- length(designs) * length(optimisers)
  stopifnot(nrow(d) == n_cells * c(layers_optimisers = dfnn_seeds,
                                   nagging = dfnn_seeds / dfnn_nagging)[[what]],
            d$hidden %in% designs, d$optimizer %in% optimisers,
            d$diverged == 0)
  d$bias <- 100 * (d$reserve / chain_ladder(dataset)$true - 1)
  d$hidden <- factor(d$hidden, levels = designs)
  d$optimizer <- factor(d$optimizer, levels = optimisers)
  d
}
closest_optimiser <- function(nagging, design) {
  n <- nagging[nagging$hidden == design]
  names(which.min(tapply(abs(n$bias), n$optimizer, mean)))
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

bias_axis <- function(values, step, pad = 0.06) {
  limits <- range(values) + c(-1, 1) * pad * diff(range(values))
  ticks <- step * (ceiling(limits[1] / step):floor(limits[2] / step))
  scale_y_continuous(limits = limits, breaks = ticks,
                     labels = pct_auto(ticks), expand = c(0, 0))
}

comparison_figure <- function(dataset, step, panel_h = 6.6, names_cm = 3.05,
                              groups_cm = 0.92) {
  cl <- chain_ladder(dataset)
  single <- bccnn_single(dataset)
  est <- bccnn_established(dataset)
  dfnn_runs <- dfnn_table(dataset, "layers_optimisers")
  dfnn_nag <- dfnn_table(dataset, "nagging")
  chosen <- sapply(designs, closest_optimiser, nagging = dfnn_nag)
  x_single <- seq_len(length(variants) + 1)
  x_est <- max(x_single) + 0.6 + seq_along(rules)
  x_dfnn <- max(x_est) + 0.6 + seq_along(designs)
  strips <- data.frame(
    x = c(x_single, x_est, x_dfnn),
    name = c(variants, "Selected by the search", rules,
             paste0(design_lab, "\n", opt_lab[chosen]))
  )
  xlim <- range(strips$x) + c(-0.6, 0.6)
  between <- c(max(x_single) + min(x_est), max(x_est) + min(x_dfnn)) / 2
  one <- data.frame(x = x_single[seq_along(variants)], y = single$variants,
                    series = seq_along(variants))
  star <- data.frame(x = max(x_single), y = single$chosen)
  seeds <- rbind(
    data.frame(x = x_est[as.integer(est$runs$rule)] +
                 strip_offsets(bccnn_seeds, 0.14),
               y = est$runs$bias_pct, series = as.integer(est$runs$rule)),
    do.call(rbind, lapply(seq_along(designs), function(k) {
      r <- dfnn_runs[dfnn_runs$hidden == designs[k] &
                       dfnn_runs$optimizer == chosen[[k]]]
      r <- r[order(r$seed)]
      stopifnot(nrow(r) == dfnn_seeds)
      data.frame(x = x_dfnn[k] + strip_offsets(nrow(r), 0.14), y = r$bias,
                 series = k)
    }))
  )
  nagging <- rbind(
    data.frame(x = x_est[as.integer(est$nagging$rule)],
               y = est$nagging$bias_pct),
    do.call(rbind, lapply(seq_along(designs), function(k) {
      n <- dfnn_nag[dfnn_nag$hidden == designs[k] &
                      dfnn_nag$optimizer == chosen[[k]]]
      n <- n[order(n$block)]
      stopifnot(nrow(n) == 2)
      data.frame(x = x_dfnn[k] + c(-0.08, 0.08), y = n$bias)
    }))
  )
  marker <- function(d, larger = 0) {
    geom_point(data = d, aes(x = x, y = y), shape = series_shape[d$series],
               fill = series_colour[d$series],
               size = series_size[d$series] + larger, colour = "white",
               stroke = 0.1, alpha = 0.92)
  }
  p <- ggplot() +
    geom_vline(xintercept = between, colour = grid_grey,
               linewidth = lwd_pt(0.5)) +
    geom_hline(yintercept = 0, colour = "black", linewidth = lwd_pt(0.9)) +
    geom_hline(yintercept = cl$bias, colour = "black",
               linewidth = lwd_pt(0.9), linetype = dashed) +
    marker(seeds) + marker(one, larger = 1.1) +
    geom_point(data = star, aes(x = x, y = y), shape = 8, colour = "black",
               size = 2.3, stroke = 0.8) +
    geom_point(data = nagging, aes(x = x, y = y), shape = 23, fill = "white",
               colour = "black", size = 2.3, stroke = 0.6) +
    scale_x_continuous(breaks = strips$x, labels = strips$name, limits = xlim,
                       expand = c(0, 0)) +
    bias_axis(c(one$y, star$y, seeds$y, nagging$y, 0, cl$bias), step) +
    theme_ch12()
  keys <- rbind(
    legend_key("Single network (one seed)", shape = 21, fill = mark_grey,
               colour = "white", size = series_size[1] + 0.5, stroke = 0.1),
    legend_key("bCCNN selected by the search", shape = 8, size = 2.3,
               stroke = 0.8),
    legend_key("Nagging predictor", shape = 23, fill = "white", size = 2.45,
               stroke = 0.6),
    key_line("True reserve (0%)"),
    key_line(paste0("Chain ladder and ccODP (", pct(cl$bias, 1), ")"),
             dashed)
  )
  note <- c(
    paste0("Nagging predictors: ", bccnn_seeds, " seeds of the bCCNN; two ",
           "blocks of ", dfnn_nagging, " seeds of the DFNN."),
    paste("DFNN optimisers: those whose nagging predictors lie closest to",
          "the true reserve."),
    paste("The distribution-free chain ladder and the ccODP give the same",
          "reserve.")
  )
  at <- function(x) left_cm + (x - xlim[1]) / diff(xlim) * panel_w
  compose(p, panel_h, names_cm,
          y_title = "Reserve bias (% of the true reserve)",
          groups = c(paste0("bCCNN, seed ", cfg$seed, "\n(one network each)"),
                     paste0("bCCNN of Gabrielli et al.\n(2020), ",
                            bccnn_seeds, " seeds"),
                     paste0("DFNN variant 4,\n", dfnn_seeds, " seeds")),
          groups_x = at(c(mean(x_single), mean(x_est), mean(x_dfnn))),
          groups_cm = groups_cm, x_title = "Neural network",
          notes = note_lines(note), keys = keys)
}

figures <- list(
  "12.1" = function() comparison_figure("baseline", step = 0.5),
  "12.2" = function() comparison_figure("superimposed_inflation", step = 0.5),
  "12.3" = function() comparison_figure("longer_reporting_delay", step = 1)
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
