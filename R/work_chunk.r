#' Function to process a chunk of calls
#'
#' Each chunk comes encapsulated in a data.frame
#'
#' @param df           A data.frame with call IDs as rownames and arguments as columns
#' @param fun          The function to call
#' @param const        Constant arguments passed to each call
#' @param rettype      Return type of function
#' @param common_seed  A seed offset common to all function calls
#' @param progress     Logical indicated whether to display a progress bar
#' @return             A list of call results (or try-error if they failed)
#' @keywords internal
work_chunk = function(df, fun, const=list(), rettype="list",
                      common_seed=NULL, progress=FALSE) {
    context = new.env()
    context$warnings = list()
    context$errors = list()
    if (progress) {
        pb = progress::progress_bar$new(total = nrow(df),
                                        format = "[:bar] :percent eta: :eta")
        pb$tick(0)
    }

    fwrap = function(..., ` id `, ` seed `=NA) {
        chr_id = as.character(` id `)
        if (!is.na(` seed `))
            set.seed(` seed `)

        result = withCallingHandlers(
            withRestarts(
                do.call(fun, c(list(...), const)),
                muffleStop = function(e)
                    if (rettype == "list") structure(e, class="error") else vec_lookup[[rettype]]
            ),
            warning = function(w) {
                wmsg = paste0("(#", chr_id, ") ", conditionMessage(w))
                context$warnings[[chr_id]] = c(context$warnings[[chr_id]], wmsg)
                invokeRestart("muffleWarning")
            },
            error = function(e) {
                emsg = paste0("(Error #", chr_id, ") ", conditionMessage(e))
                if (!is.na(` seed `)) {
                    cur_state = sample(1:100)
                    set.seed(` seed `)
                    prev_state = sample(1:100)
                    if (! all(cur_state == prev_state))
                        emsg = paste0(emsg, " [seed: ", ` seed `, "]")
                }
                context$errors[[chr_id]] = emsg
                invokeRestart("muffleStop", emsg)
            }
        )

        if (progress)
            pb$tick()
        result
    }

    if (is.null(df$` id `))
        df$` id ` = seq_along(df[[1]])

    if (!is.null(common_seed))
        df$` seed ` = (df$` id ` + as.double(common_seed) - 1) %% .Machine$integer.max

    re = .mapply(fwrap, df, NULL)
    if (rettype != "list")
        re = unlist(re, use.names=FALSE)
    names(re) = df$` id `
    list(result = re, warnings = context$warnings, errors = context$errors)
}

#' Create a function to process chunks on a worker
#'
#' @inheritParams work_chunk
#' @return A closure that accepts a chunk and calls `work_chunk` with the captured arguments
#' @keywords internal
make_runner = function(fun, const=list(), rettype="list", common_seed=NULL) {
    force(fun)
    force(const)
    force(rettype)
    force(common_seed)

    function(df) {
        work_chunk(df, fun, const, rettype, common_seed)
    }
}
