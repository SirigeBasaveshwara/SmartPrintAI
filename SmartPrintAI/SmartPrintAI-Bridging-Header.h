#ifndef SmartPrintAI_Bridging_Header_h
#define SmartPrintAI_Bridging_Header_h

#include <cups/cups.h>

static inline int SPGetActiveJobs(cups_job_t **jobs) {
    *jobs = NULL;

    int count = cupsGetJobs2(
        CUPS_HTTP_DEFAULT,
        jobs,
        NULL,
        1,
        CUPS_WHICHJOBS_ACTIVE
    );

    if (count < 0) {
        *jobs = NULL;
        return -1;
    }

    return count;
}

static inline void SPFreeJobs(int count, cups_job_t *jobs) {
    if (jobs != NULL && count > 0) {
        cupsFreeJobs(count, jobs);
    }
}

static inline int SPJobID(cups_job_t *jobs, int index) {
    return jobs[index].id;
}

static inline const char *SPJobTitle(cups_job_t *jobs, int index) {
    return jobs[index].title;
}

static inline const char *SPJobPrinter(cups_job_t *jobs, int index) {
    return jobs[index].dest;
}

static inline int SPJobState(cups_job_t *jobs, int index) {
    return jobs[index].state;
}

static inline int SPCancelJob(const char *printer, int jobID) {
    return cupsCancelJob2(
        CUPS_HTTP_DEFAULT,
        printer,
        jobID,
        0
    ) < IPP_STATUS_ERROR_BAD_REQUEST;
}

#endif
