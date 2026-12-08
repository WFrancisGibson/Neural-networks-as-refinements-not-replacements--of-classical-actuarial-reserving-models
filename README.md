# Neural networks as refinements, not replacements, of classical actuarial reserving models
 
William Francis Gibson, MCom Actuarial Science, Stellenbosch University;
supervisor Rob Clover.
 
This folder holds the R code behind Draft 7 of the thesis, and only that
code: the simulation of the three SynthETIC datasets, the distribution-free
chain ladder, the cross-classified over-dispersed Poisson (ccODP) model, the
blended cross-classified neural network (bCCNN), the feature-dependent
development factor neural network (DFNN), the computational costs, and the
scripts that draw the figures of Draft 7. Every name in the code follows the
terms of Draft 7. The fits themselves (some 3 700 hours of single-session
run time) are in a results folder beside this one,
`Masters-Research-R-draft7-results`, from which every table and figure of
Draft 7 can be drawn again without fitting a neural network.
 
Contents: [Abstract](#abstract), [Chapter 1 Introduction](#1-introduction),
[Main aims of the research](#main-aims-of-the-research),
[Map from Draft 7 to the code](#map-from-draft-7-to-the-code),
[Layout](#layout), [Setup](#setup), [Run order](#run-order),
[Reproducing the Draft 7 figures and tables from the saved results](#reproducing-the-draft-7-figures-and-tables-from-the-saved-results),
[Tests and lint](#tests-and-lint)
 
The abstract and Chapter 1 below are copied verbatim from Draft 7.
 
## Abstract
 
The chain ladder remains the backbone of claims reserving in actuarial science. With growing research in machine learning and neural networks, new methodologies have been developed to use neural networks to estimate insurance companies' claims reserves. However, their application has remained relatively limited, possibly due to complexity, feasibility, and practicality. This study builds on the paradigm of using neural networks to improve established reserving methodologies, such as the chain ladder and cross-classified over dispersed Poisson models, to estimate reserves more accurately. It applies this initiation strategy to two neural network frameworks, compared for the first time in the literature using a consistent simulated dataset.
 
The main objective is to investigate whether building neural networks on established reserving models can improve performance and make them more practical and feasible in a reserving context. Using three simulated datasets, this research pioneers a chain ladder initialised, feature dependent development factor neural network and compares it with an established neural network that uses a skip connection and an over dispersed Poisson model embedding, with a pioneering application of a rolling-origin approach. These frameworks were also optimised across initialisation strategies, activation functions, depth, number of neurons, optimisers, dropout rate and early stopping across three simulated datasets. To ensure stable year-to-year validation results, nagging predictors were also used in the estimates for the two neural networks.
 
The chain ladder initialised variants of the feature dependent neural networks outperformed the chain ladder and the established neural network embeddings framework. The computational cost was also low compared to the other neural network frameworks, motivating the practicality and feasibility of these variants. However, neural networks are quite data intensive to train and fit on the upper triangle in a claims reserving context. The established neural network reserving framework provided little noticeable improvement over the over-dispersed Poisson model on which it was built. Nagging predictors did improve the results obtained from these neural networks and would be recommended in a practical application of neural networks. These findings show that by using neural networks within an actuarially established framework, reserve estimates could be more accurate, and neural networks may have a place in practical reserving.
 
Key words:
 
Reserving, Neural network, Data partition, Chain ladder, Feature-dependent development factors, Blended cross-classified neural network, Rolling-origin, Chain ladder initialised neural network
 
## 1 Introduction
 
Insurance companies require accurate estimates of outstanding claims reserves, because reserve estimates feed into pricing reviews, capital management, supervisory capital requirements and strategic planning. Therefore, the choice of reserving model carries significant practical consequences for the solvency, competitiveness and overall strategic direction of the insurance company.
 
Historically, the actuarial profession and, in turn, insurance companies have relied on the chain ladder methods as the standard for claims reserving. Today, rising computational power, and a growing body of machine learning literature have prompted researchers to explore more complex alternatives (Richman & Wüthrich, 2026a, 2026b). Following this significant increase of research within machine learning, the focus has shifted to pioneering more complex reserving methodologies and paradigms. Neural networks, specifically, have emerged as promising frameworks that could allow insurance companies to estimate outstanding claims reserves more accurately (Blier-Wong, Cossette, Lamontagne & Marceau, 2021).
 
Neural networks can learn structures in claims data, such as the effect of individual claim features, that the chain ladder and other established reserving models cannot account for. Richman and Wüthrich (2026a, 2026b) noted that machine learning methods for individual claims reserving remained predominantly a research domain, partly because they are complex to implement. Neural networks might also lack the interpretability required by regulators and by the management of insurance companies (Blier-Wong et al., 2021; Richman, 2022), and they are more time consuming to implement, fit and validate than established actuarial reserving models.
 
One strand of the literature responds to these concerns by starting from an established actuarial model and using a neural network to improve it. Wüthrich (2018) refined the development factors of the distribution-free chain ladder of Mack (1993) with individual claim features, in what this research calls the feature-dependent development factor neural network (DFNN). Gabrielli, Richman and Wüthrich (2020) embedded the cross-classified over-dispersed Poisson (ccODP) model in a neural network through a skip connection, in the so-called blended cross-classified neural network (bCCNN).
 
The following research follows the same strand. The research contained in this thesis contributes to this existing body of research founded on the premise of using an established actuarial reserving framework and improving it with a neural network. This thesis investigates the adequacy, practicality, and accuracy of established neural network claims reserving frameworks on new simulated data, relative to well-established traditional reserving methodologies such as the ccODP model and the distribution-free chain ladder.
 
This thesis aims to pioneer the implementation of a chain ladder initialised neural network for the estimation of feature dependent development factors. This is built on the methodology proposed by Wüthrich (2018), drawing a comparison between two established neural network frameworks on simulated datasets, namely, the bCCNN from Gabrielli et al. (2020), and the feature dependent development factor neural network approach of Wüthrich (2018).
 
### Research problem statement
 
Neural networks can add complexity to the reserving process for the insurance company. Neural networks may have many more parameters than the established reserving models, require choices of architecture, depth of the neural network, activation function, optimiser and stopping rule, take longer to fit and give reserve estimates that change with the random initialisation of the neural network. Taylor (2019) cautioned that more complex elaborate reserving models have the risk of over-parameterisation and that neural networks require additional care and skill when they are used for forecasting, as in a reserving context. The application of neural networks in claims reserving therefore calls for a thorough investigation of how they are calibrated, which this research provides.
 
This thesis aims to address these overarching research problems in the existing literature — whether the additional complexity of neural networks is justified by significantly improved reserve estimates relative to more traditional reserving methodologies such as the distribution-free chain ladder and the ccODP.
 
Whether the required training time, judgement, and overall complexity of these frameworks are justified by the reserve predictions that these models produce, is explored and discussed by this research. Complementary to this exploration is whether a more thorough neural network architecture implementation and optimisation framework leads to a more feasible practical implementation of neural networks. In this research, reserve accuracy refers to the bias of the reserve estimate relative to the true outstanding claim amounts. Feasibility refers to the stability of the estimate across the random initialisations, the training time and the judgement needed to calibrate the neural network.
 
Three gaps in the literature define the problem more closely. First, the DFNN and the bCCNN have each been compared only with the established model on which they are built and both were fitted on simulated data from the individual claims simulation machine of Gabrielli and Wüthrich (2018). Avanzi, Taylor, Wang and Wong (2021) argued that this simulation machine generates a development structure that suits multiplicative models such as the chain ladder. On such data, a neural network has little structure to learn beyond the established reserving model. The two neural network reserving frameworks have also not been compared with each other on the same data.
 
Second, the training of both frameworks received relatively limited attention in the literature. Wüthrich (2018) used a single hidden layer, a random initialisation and no early stopping. The random training of both neural networks can also produce reserve estimates that vary from one seed to another, which an insurer would not welcome in its year-to-year results.
 
Third, the validation of the bCCNN, on which its hyperparameter optimisation depends, measures performance only within the observed triangle. Gabrielli et al. (2020) validated the bCCNN on a claim-level split of the observed upper triangle. The rolling-origin validation that Al-Mudafer, Avanzi, Taylor and Wong (2022) applied to mixture density networks (MDNs), which measures performance on later calendar years, has not yet been applied to the bCCNN. Balona and Richman (2020) and Avanzi, Richman, Wong, Wüthrich, and Xie (2026) proposed similar rolling-origin validation methods that have not year been applied to the bCCNN reserving framework. This research therefore investigates three different data partition strategies for the bCCNN.
 
### Research questions
 
The overall research question of this research is whether using an established actuarial reserving framework, such as the distribution-free chain ladder and the ccODP model, could be materially improved by using neural networks. Complementary to this is whether the neural network reserving paradigms are improved by using an established reserving model as their base. The research questions set out below underpin this overall aim.
 
The first research question considered in this thesis relates to how the bCCNN, pioneered by Gabrielli et al. (2020), and the DFNN, pioneered by Wüthrich (2018), compare in terms of bias, trainability, training time, accuracy, reserve estimates and process and estimation uncertainty. The paradigm implemented by the bCCNN of boosting a ccODP model with a neural network is also extended to the DFNN. Instead of randomly initialising the neural network, one variant of the DFNN is initialised at the chain ladder development factors and hence starts to learn improvements from this position, instead of first having to learn the chain ladder development factors and then training to improve these development factors by using claim-level features.
 
The second research question in this thesis covers the comparison of these frameworks across simulated datasets, since using simulated data allows the lower triangle to be known. The research contained in this thesis uses simulated data produced by the synthetic experience tracking insurance claims (SynthETIC) framework, pioneered by Avanzi et al. (2021). The SynthETIC simulations allow for more complex development patterns, superimposed inflation and reporting delays. Hence, these neural network paradigms can be compared to investigate whether they improve the reserve estimate accuracy on the simulated datasets. Additionally, these neural network reserving frameworks will be compared relative to the more established reserving models.
 
Thirdly, the research question focuses on improving, extending and comparing the established neural network architectures of the DFNN and the bCCNN across other hyperparameter and architecture decisions. Complementary to the architecture changes, such as depth and number of neurons the activation functions and optimisers for the DFNN will also be investigated to analyse the impact these decisions could have on the results of the DFNN and the bCCNN. Another related concern is that since these models' initialisation and training procedures are stochastic, the results might be more volatile than tolerable in practice. This variability could lead to a variable year-to-year reserve estimate and hence might make it more difficult for the insurance company to allocate capital, perform rating reviews and ultimately execute strategic business decisions. This variability is generally not welcomed in the year-to-year financial results of the insurance company. Hence, network aggregating (nagging), proposed by Richman and Wüthrich (2020), could reduce bias and improve estimation stability for both the DFNN and the bCCNN.
 
Finally, the research question covers the practicality of neural networks reserving models, which might have been limited by the difficulty in obtaining a validation dataset from a run-off triangle. Related to this is to investigate the impact of the claim-level split as implemented by Gabrielli et al. (2020) and the two rolling-origin partition strategies pioneered by this research. A time-aware rolling-origin split could allow better analysis of the performance across various valuation dates for the bCCNN in particular. The DFNN could also be improved in several ways, for example, with more claim-level features, embedding layers, different neural network architectures, and more thorough feature pre-processing.
 
### Importance of the research
 
The research makes three contributions. First, to the author’s knowledge, it gives the first comparison of the DFNN and the bCCNN on the same dataset. It is also the first application of either framework to SynthETIC data that include superimposed inflation and longer reporting delays. Second, it proposed a chain ladder initialisation of the DFNN, under which the homogeneous chain ladder is nested within the neural network before training. This also makes the comparison with the ccODP initialised bCCNN more like for like. Third, it applies a rolling-origin partition to the validation and hyperparameter optimisation of the bCCNN. For practitioners, the results show whether, and under which training choices, the additional complexity of a neural network reserving model is justified. The comparison could serve as a practical reference for future work on implementing neural networks in a reserving context.
 
### Research design and methodology
 
The research uses simulated datasets. SynthETIC (Avanzi et al., 2021) is used to simulate three individual claims portfolios: a baseline portfolio that reflects the default bodily injury settings of SynthETIC, a portfolio with an additional 15% superimposed inflation, and a portfolio with longer reporting delays. Each portfolio covers 20 accident years and is aggregated into annual run-off triangles. Because the claims are simulated, the lower triangle, and therefore the true outstanding claims, is known, which allows the reserve estimates to be back-tested (Gabrielli & Wüthrich, 2019).
 
The distribution-free chain ladder and the ccODP model are fitted to each dataset as the established reserving models. The DFNN is trained using four procedures, namely, the procedure of Wüthrich (2018), the same procedure with early stopping, the chain ladder initialisation, and the chain ladder initialisation with early stopping. Each procedure is run with shallow and deeper architectures, ten optimisers and two coding approaches to feature pre-processing, and is validated on an accident year ordered split of the observed cells in the triangle. The bCCNN is fitted with the claim-level split of Gabrielli et al. (2020) and with a rolling-origin partition. A grid search over the architecture, activation function, dropout rate, optimiser and batch size, combined with three stopping rules, optimises the hyperparameters. Every neural network is fitted with 20 random seeds and nagging predictors over the seeds.
 
The models are compared on the bias of the reserve estimate as a percentage of the true outstanding claim amounts, the standard deviation (SD) of the reserve estimate across the seeds, the training time, and the validation and test deviance. The uncertainty of the reserve is measured by the root mean squared error of prediction (RMSEP), split into process and estimation error. This is done for the distribution-free chain ladder, the ccODP model and the bCCNN, the last two through a parametric bootstrap. All the models are implemented in R (R Core Team, 2026) using Keras (Kalinowski, Allaire & Chollet, 2026). All model training and computations are carried out on a virtual machine allocated 12 virtual processors and 322 GB of memory. The underlying processor is an Intel Xeon W-2245 (3.90 GHz) on the virtual machine.
 
Finally, this research then compares the selected bCCNN and DFNN architectures on all three simulated datasets in the terms of: the bias and accuracy of the reserve estimates, trainability, training time, and process and estimation uncertainty, together with the practicality of each framework.
 
### Limitations and assumptions
 
The research is limited to the DFNN and the bCCNN because both start from an established actuarial model. Recurrent neural networks and individual claims reserving models are reviewed in Chapter 6 but not implemented, since they move away from that starting point and require more data and longer training.
 
The research uses simulated data only. The key assumption is that the three SynthETIC portfolios are realistic enough to reveal differences between the models, although simulated portfolios may have simpler interactions, development patterns and calendar-year trends than real portfolios. The Schedule P data of the National Association of Insurance Commissioners (NAIC), used elsewhere in the literature, do not contain the claim-level features that the DFNN requires. The Synthetic paid loss and incurred cost experience (SPLICE) simulator (Avanzi, Taylor & Wang, 2023) is not used because neither framework uses case estimates. In the superimposed inflation portfolio, the inflation does not change the relativities of the claim features.
 
The uncertainty of the DFNN reserve is not quantified, because bootstrapping the 19 neural networks of each fitted DFNN would be computationally intensive. The uncertainty comparison in the first research question is therefore limited to the bCCNN and the two established reserving models. Like the distribution-free chain ladder, the DFNN assumes that the development factors do not depend on the accident year, and this research does not test the assumption.
 
This research selects the DFNN on each dataset by the lowest mean validation loss. The validation rows are a time-aware hold-out of the latest observed accident years, but the same rows also decide when each neural network stops training and whether it returns to the chain ladder development factor. The validation loss is therefore only partly out-of-sample, and it scores one-period development factors rather than the projected reserve. A more thorough approach would select the DFNN with a rolling-origin approach, such as the time-aware rolling-origin partition that this research uses for the bCCNN, in which test cells in later calendar years, which play no part in training, score each candidate architecture.
 
### Research outline
 
Chapter 2 sets out the two established reserving frameworks, the distribution-free chain ladder and the ccODP model, which are both the foundations and the benchmarks of the neural networks. Chapter 3 gives an overview of neural networks that form a baseline for the neural networks that are used in this research to improve the established reserving frameworks, from architecture and feature pre-processing to training, regularisation, validation and hyperparameter optimisation. Chapters 4 and 5 review the DFNN and the bCCNN in detail and identify the gaps that the second and third research questions address. Chapter 6 places the two frameworks within the remaining neural network reserving literature and explains why the research is limited to them. Chapter 7 describes the simulated data. Chapters 8 and 9 set out the methodology for the DFNN and the bCCNN, including the differences from and additions to the original frameworks. Chapters 10 and 11 present the results for the DFNN and the bCCNN, each against its established model. Chapter 12 provides the comparison between the two neural network reserving models. Finally, Chapter 13 provides the conclusion and recommends areas for further research.
 
## Main aims of the research
 
The overall question is whether an established actuarial reserving model,
the distribution-free chain ladder or the ccODP model, is materially improved
by a neural network built on it. The research questions of Chapter 1, one
line each:
 
1. How do the bCCNN (Gabrielli et al., 2020) and the DFNN (Wüthrich, 2018)
   compare in bias, trainability, training time, accuracy, reserve estimates
   and process and estimation uncertainty, with the DFNN also initialised at
   the chain ladder development factors?
2. How do the two frameworks compare across the three simulated SynthETIC
   datasets, and against the distribution-free chain ladder and the ccODP?
3. Do other architecture and hyperparameter choices (depth, neurons,
   activation function, optimiser, stopping rule) and nagging predictors
   improve the DFNN and the bCCNN and make them more stable?
4. Are neural network reserving models practical, comparing the claim-level
   split of Gabrielli et al. (2020) with the two rolling-origin partition
   strategies for the bCCNN?
 
 
 
## Project layout
 
### This project
 
```
analysis/
  00_setup.R                       sourced first by every script: packages,
                                   config.yml, paths, seed, the functions of R/
  00_claim-simulation/             SynthETIC claims simulation.R, data
                                   fingerprint.R (fingerprints/<dataset>.csv),
                                   claims triangles.R, SynthETIC claims
                                   description.R, SynthETIC feature impact.R
  01_distribution-free-chain-ladder/
                                   distribution-free chain ladder fit.R
  02_ccODP/                        ccODP fit.R
  03_bCCNN/                        bCCNN fit.R, bCCNN partitions.R, bCCNN
                                   bootstrap fit.R, bCCNN bootstrap analysis.R,
                                   bCCNN grid fit.R, bCCNN grid analysis.R,
                                   bCCNN hyperparameter search.R
  04_DFNN/                         DFNN cells.R, DFNN fit.R, DFNN analysis.R,
                                   DFNN learning cells.R
  05_computational-costs/          computational costs.R
  06_thesis-figures/               Chapter 10 DFNN figures.R, Chapter 11 ccODP
                                   and bCCNN figures.R, Chapter 12 comparison
                                   figures.R
R/                                 functions only
  triangles.R                      claims triangles, claim-level split,
                                   rolling-origin partitions
  loss functions.R                 Poisson deviance
  reserves.R                       reserve tables, back-test against the true
                                   reserves, RMSEP tables
  ccodp.R                          ccODP model, Pearson and deviance
                                   dispersion, parametric bootstrap
  nn_models.R                      bCCNN: network, fit, rolling origin,
                                   stopping rules, bootstrap, grid runs
  dfnn.R                           DFNN: optimisers, networks, runs, chain
                                   ladder initialisation, balance correction,
                                   zero claim features, reserves
  tuning.R, bccnn_tuning.R         rolling-origin hyperparameter search
  runs.R                           runs saved one file each, shared by several
                                   R sessions, with their training times
  claims_description.R             descriptions of the simulated claims
  data_fingerprint.R               fingerprint of a simulated dataset
config.yml                         seed, datasets, hyperparameters, paths;
                                   profiles numeric_coding, quick,
                                   quick_numeric_coding
renv.lock                          the R packages
requirements.txt                   the Python packages of the fits (Keras,
                                   TensorFlow), pinned
.lintr                             lint settings
```
 
### Folders the scripts write
 
Every script writes for the dataset of its session (`DATASET`) under
`RUN_ROOT` (default: this folder). None of these is edited by hand.
 
| Folder | Content |
|---|---|
| `data/raw/<dir>/` | the simulated claims of a dataset (`baseline`, `superimposed-inflation`, `longer-reporting-delay`); another folder with `RAW_DIR`; always relative to this folder, not `RUN_ROOT` |
| `data/interim/<dataset>/` | `triangles.rds`, `cumulative_triangle.csv`, the DFNN cells and network inputs |
| `data/processed/<dataset>/` | the fits: one `.rds` file per run, with its training times |
| `models/<dataset>/` | the Keras models (`.keras`) |
| `output/tables/<dataset>/<folder>/` | tables (`.csv`), `<folder>` as in `analysis/` (`00_claim-simulation/data-description`, `00_claim-simulation/feature-impact`, `01_distribution-free-chain-ladder`, `02_ccODP`, `03_bCCNN`, `04_DFNN/dummy-coding`, `04_DFNN/numeric-coding`, `05_computational-costs`) |
| `output/figures/thesis/chapter-<k>/` | the figures of the research |
| `output/logs/<dataset>/` | `sessionInfo.txt` of the last script run |
| `data/processed/quick/`, `models/quick/`, `output/quick/` | the same under the `quick` profiles |
 
### The results folder
 
`Research-results`  has
the same layout without `data/raw` and `models`:
 
```
data/interim/<dataset>/            triangles.rds, cumulative_triangle.csv,
                                   dfnn_cells.rds, dfnn_<coding>_inputs.rds
data/processed/<dataset>/
  bccnn_fit_<variant>.rds                          the three bCCNN variants
  bccnn_bootstrap_<variant>_c<k>.rds               1 000 refits in 20 chunks
  bccnn_grid_fit_<run>.rds                         2 880 grid runs
  bccnn_tuning_search.rds, bccnn_tuning/           the hyperparameter search
  dfnn_<coding>_fit_variant_4_adam.rds             Table 10.16, before and
  dfnn_<coding>_fit_variant_4_adam_balance_correction.rds   after
  dfnn_<coding>_fit_<initialisation>_<hidden>_<optimiser>_<variant>_s<seed>.rds
                                                   2 x 1 200 runs per coding
  dfnn_homogeneous.rds, dfnn_zero_claim_features.rds
output/tables/<dataset>/...        the tables of the map above
```
 
`<dataset>` is `baseline`, `superimposed_inflation` or
`longer_reporting_delay`; `<coding>` is `dfnn_dummy_coding` or
`dfnn_numeric_coding`.
 
## Setup
 
1. **R 4.6.1** and the packages of `renv.lock`. renv is not activated in the
   project; install the locked versions into the user library:
 
```
Rscript -e "install.packages('renv', repos = 'https://cloud.r-project.org')"
Rscript -e "renv::restore(lockfile = 'renv.lock', library = .libPaths()[1], prompt = FALSE)"
```
 
   `Rscript` stands for the Rscript of R 4.6.1. Where R is not on the PATH,
   write `& "C:\Program Files\R\R-4.6.1\bin\Rscript.exe"` in PowerShell.
2. **Python with Keras and TensorFlow**, only for the fit scripts (the five
   scripts that load keras3: `bCCNN fit.R`, `bCCNN bootstrap fit.R`,
   `bCCNN grid fit.R`, `bCCNN hyperparameter search.R`, `DFNN fit.R`).
   Keras runs on Python through reticulate. `analysis/00_setup.R` declares
   the pinned packages of `requirements.txt` (Python 3.12), and reticulate
   builds that environment with uv the first time a script loads keras3
   (internet needed). To use an environment of your own built from
   `requirements.txt`, set `RETICULATE_PYTHON=<path>/python.exe` in
   `.Renviron`.
3. **`.Renviron`** in this folder for the settings of the
   computer, for example `RAW_DIR=<folder of the simulated claims>`. R lets
   that file win over the shell.
 
Never define a variable `RUN_DIR`: with it keras3 adds a TensorBoard
callback to every fit.
 
### Environment variables
 
| Variable | Values | Meaning |
|---|---|---|
| `DATASET` | `baseline` (default), `superimposed_inflation`, `longer_reporting_delay` | the dataset of the R session ( Section 7.3) |
| `R_CONFIG_ACTIVE` | empty, `numeric_coding`, `quick`, `quick_numeric_coding` | profile of `config.yml`. `numeric_coding`: the DFNN scripts with numeric coding of the age of claimant (empty: dummy coding). `quick`: small settings for a fast check that every script runs, its fits and outputs apart. `quick_numeric_coding`: both |
| `VALIDATION` | `rolling_origin` (default), `claim_level_split` | early stopping of the bCCNN (Section 9.4.1 and Section 9.4.2) |
| `FINAL_FIT` | `refit` (default), `partition` | the final bCCNN: refitted on the whole triangle, or the network of the final rolling-origin partition (rolling origin only) |
| `RUN_ROOT` | a folder (default: this folder) | where interim files, fits and outputs go; relative to this folder or absolute |
| `RAW_DIR` | a folder (default `data/raw`) | the simulated claims of all datasets |
| `CH4_FIG_DIR`, `CH9_FIG_DIR`, `CH10_FIG_DIR`, `CH11_FIG_DIR`, `CH12_FIG_DIR` | a folder | another folder for the figures of that chapter |
 
The three bCCNN variants of Section 9.6.1 are `VALIDATION` and
`FINAL_FIT` together: claim-level split (`claim_level_split`, always a
refit), rolling-origin refit (`rolling_origin`, `refit`) and rolling-origin
partition (`rolling_origin`, `partition`).

 
## Run order
 
Every script runs from this folder, top to bottom, for the dataset (and
variant, profile) of its environment. A fit script saves every run in its
own file under `data/processed/<dataset>/` and leaves out the runs already
saved, so a stopped script resumes where it stopped; delete a run file to fit
it again. The fit scripts need Keras; every other script reads saved results
and does not.
 
 
### One dataset, one coding
 
In the order below, with `DATASET` set (default `baseline`):
 
| # | Script | Reads | Writes |
|---|---|---|---|
| 1 | `analysis/00_claim-simulation/SynthETIC claims simulation.R` | `config.yml` | `data/raw/<dir>/`: `claims.csv`, `transactions.csv`, the design of the claim features |
| 2 | `analysis/00_claim-simulation/data fingerprint.R` | the simulated claims | compares them with `analysis/00_claim-simulation/fingerprints/<dataset>.csv` and stops at a difference (argument `check`: a missing fingerprint is an error) |
| 3 | `analysis/00_claim-simulation/claims triangles.R` | the simulated claims | `data/interim/<dataset>/triangles.rds`, `cumulative_triangle.csv` |
| 4 | `analysis/00_claim-simulation/SynthETIC claims description.R`, `SynthETIC feature impact.R` | the simulated claims | Tables 7.1, 7.2, B.1 to B.9 |
| 5 | `analysis/01_distribution-free-chain-ladder/distribution-free chain ladder fit.R` | `triangles.rds` | Tables 10.1 to 10.5 |
| 6 | `analysis/02_ccODP/ccODP fit.R` | `triangles.rds` | Tables 11.1 to 11.3, D.1 to D.3 (parametric bootstrap, 1 000 simulations per dispersion estimate) |
| 7 | `analysis/03_bCCNN/bCCNN fit.R`, once per variant: default (rolling-origin refit), `FINAL_FIT=partition`, `VALIDATION=claim_level_split` | `triangles.rds` | `bccnn_fit_<variant>.rds`, `bccnn_<variant>_*.csv` |
| 8 | `analysis/03_bCCNN/bCCNN partitions.R` | `triangles.rds` | Figure 9.1, the counts of Table 9.2 |
| 9 | `analysis/03_bCCNN/bCCNN bootstrap fit.R`, once per variant as in step 7 | `bccnn_fit_<variant>.rds` | `bccnn_bootstrap_<variant>_c<k>.rds` (1 000 refits, 20 files) |
| 10 | `analysis/03_bCCNN/bCCNN bootstrap analysis.R`, once per variant | the fit and its refits | Tables 11.11, 11.19, 11.27, D.9, D.16, D.23 |
| 11 | `analysis/03_bCCNN/bCCNN grid fit.R` (after the rolling-origin refit of step 7: the fixed rule reads its steps off that fit) | `triangles.rds`, `bccnn_fit_rolling_origin_refit.rds` | `bccnn_grid_fit_<run>.rds` (2 880 runs) |
| 12 | `analysis/03_bCCNN/bCCNN grid analysis.R` | the grid runs | Tables 9.1, 11.8, 11.9 and their counterparts, D.6 to D.8 and their counterparts |
| 13 | `analysis/03_bCCNN/bCCNN hyperparameter search.R` (one R session) | `triangles.rds` | `bccnn_tuning_search.rds`, `bccnn_tuning/`, Tables 11.10, 11.18, 11.26 |
| 14 | `analysis/04_DFNN/DFNN cells.R`, once with no profile and once with `R_CONFIG_ACTIVE=numeric_coding`, one after the other, before any DFNN fit | the simulated claims | `data/interim/<dataset>/dfnn_*`, `data/processed/<dataset>/dfnn_homogeneous.rds`, `dfnn_zero_claim_features.rds` |
| 15 | `analysis/04_DFNN/DFNN fit.R`, per coding; the argument `main`, `random_initialisation` or `cl_initialisation` fits one part (no argument: all three) | the DFNN cells | `dfnn_<coding>_fit_<run>.rds` |
| 16 | `analysis/04_DFNN/DFNN analysis.R`, per coding | the cells and the fits | Tables 10.6 to 10.16, C.1 to C.76 |
| 17 | `analysis/04_DFNN/DFNN learning cells.R` (`baseline`, as in Draft 7) | the DFNN cells | Figure 4.1 |
| 18 | `analysis/05_computational-costs/computational costs.R` (at any moment, also while fits run) | every run file | Tables 12.4, 12.5, D.10, D.17, D.24, the run times of Appendix C |
 