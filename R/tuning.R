hp_label <- function(hp) {
  if (length(hp) == 0) return("(defaults)")
  paste0(names(hp), "=",
         vapply(hp, function(v) paste(v, collapse = "-"), ""),
         collapse = ", ")
}

hp_grid <- function(candidates) {
  candidates <- lapply(candidates, as.list)
  idx <- expand.grid(lapply(candidates, seq_along), KEEP.OUT.ATTRS = FALSE)
  lapply(seq_len(nrow(idx)), function(r) {
    Map(function(vals, k) vals[[k]], candidates, unlist(idx[r, ]))
  })
}

hp_check <- function(hp, tunable) {
  stopifnot("not a tunable hyperparameter" = names(hp) %in% tunable)
}

tscv_summary <- function(runs, hp) {
  per_seed <- vapply(split(runs, runs$seed), function(r) {
    sum(r$loss) / sum(r$n_test)
  }, 0)
  score <- mean(per_seed)
  if (!is.finite(score)) score <- Inf
  first <- runs[runs$seed == runs$seed[1], ]
  list(hp = hp,
       label = hp_label(hp),
       score = score,
       score_sd = if (length(per_seed) > 1) sd(per_seed) else NA_real_,
       score_baseline = sum(first$loss_baseline) / sum(first$n_test),
       per_seed = per_seed,
       runs = runs)
}

tuning_table <- function(scored) {
  rows <- lapply(scored, function(x) {
    hp <- lapply(x$hp, function(v) paste(v, collapse = "-"))
    steps <- tapply(x$runs$steps, x$runs$origin, mean)
    data.frame(hp,
               label = x$label,
               score = x$score,
               score_sd = x$score_sd,
               n_seeds = length(x$per_seed),
               score_baseline = x$score_baseline,
               ratio_to_baseline = x$score / x$score_baseline,
               as.list(setNames(steps, paste0("mean_steps_", names(steps)))),
               check.names = FALSE)
  })
  cols <- unique(unlist(lapply(rows, names)))
  rows <- lapply(rows, function(r) {
    r[setdiff(cols, names(r))] <- NA
    r[cols]
  })
  tab <- do.call(rbind, rows)
  tab <- tab[order(tab$score), ]
  rownames(tab) <- NULL
  tab
}

tune_search <- function(score_fn,
                        candidates,
                        method = "successive",
                        start = list(),
                        order = names(candidates),
                        cache_dir = NULL,
                        verbose = TRUE) {
  if (!is.null(cache_dir)) {
    dir.create(cache_dir, recursive = TRUE, showWarnings = FALSE)
  }
  cache <- list()
  score <- function(hp) {
    key <- hp_label(hp)
    if (is.null(cache[[key]])) {
      file <- if (!is.null(cache_dir)) {
        file.path(cache_dir,
                  paste0(gsub("[^A-Za-z0-9.=-]+", "_", key), ".rds"))
      }
      if (!is.null(file) && file.exists(file)) {
        res <- readRDS(file)
      } else {
        t0 <- Sys.time()
        res <- score_fn(hp)
        res$run_time <- as.numeric(Sys.time() - t0, units = "secs")
        if (!is.null(file)) save_run(res, file)
      }
      cache[[key]] <<- res
      if (verbose) {
        cat(sprintf("%s %s: score %.6g (baseline %.6g), %.0f s\n",
                    format(Sys.time(), "%H:%M"),
                    key,
                    res$score,
                    res$score_baseline,
                    res$run_time))
      }
    }
    cache[[key]]
  }

  if (method == "grid") {
    sets <- hp_grid(candidates)
    s <- vapply(sets, function(hp) score(hp)$score, 0)
    best <- sets[[which.min(s)]]
    path <- NULL
  } else {
    stopifnot(all(order %in% names(candidates)))
    best <- start
    path <- data.frame(step = 0, tuned = "start", label = hp_label(best),
                       score = score(best)$score)
    for (name in order) {
      values <- as.list(candidates[[name]])
      stopifnot("NULL candidate" = !vapply(values, is.null, TRUE))
      if (!is.null(best[[name]]) &&
            !any(vapply(values, identical, TRUE, best[[name]]))) {
        values <- c(list(best[[name]]), values)
      }
      trials <- lapply(values, function(v) {
        hp <- best
        hp[[name]] <- v
        hp
      })
      s <- vapply(trials, function(hp) score(hp)$score, 0)
      if (min(s) < score(best)$score) best <- trials[[which.min(s)]]
      path <- rbind(path, data.frame(step = nrow(path), tuned = name,
                                     label = hp_label(best),
                                     score = score(best)$score))
    }
  }
  list(method = method,
       best = best,
       best_score = score(best)$score,
       table = tuning_table(cache),
       path = path,
       scored = unname(cache))
}

tuning_runs <- function(search) {
  do.call(rbind, lapply(search$scored, function(x) {
    cbind(label = x$label, x$runs)
  }))
}

tuning_best <- function(search) {
  data.frame(hyperparameter = names(search$best),
             value = vapply(search$best, paste, "", collapse = ", "))
}
