import type { Commune, JobStatus, PayUnit, ReportReason, ReportStatus, ReviewIssue } from "@/types/goombo";

const fcfa = new Intl.NumberFormat("fr-FR", { maximumFractionDigits: 0 });

/** 12500 -> "12 500 FCFA". Amounts are integers, never floats. */
export function formatFCFA(amount: number): string {
    return `${fcfa.format(amount)} FCFA`;
}

/** "2250788016204" -> "+225 07 88 01 62 04" */
export function formatPhone(phone: string | null | undefined): string {
    if (!phone) return "";
    if (phone.startsWith("225") && phone.length === 13) {
        const local = phone.slice(3).replace(/(\d{2})(?=\d)/g, "$1 ");
        return `+225 ${local}`;
    }
    return `+${phone}`;
}

/** The API sends "YYYY-MM-DD HH:MM:SS" or ISO 8601. */
export function formatDate(value: string): string {
    return new Date(value.replace(" ", "T")).toLocaleString("fr-FR", {
        day: "2-digit",
        month: "short",
        year: "numeric",
        hour: "2-digit",
        minute: "2-digit",
    });
}

/** Day only: "12 janv. 2027". */
export function formatDay(value: string): string {
    return new Date(value.replace(" ", "T")).toLocaleDateString("fr-FR", { day: "2-digit", month: "short", year: "numeric" });
}

// Labels and badge tones of the domain enums, one Record per enum, keyed by the API value.

export const JOB_STATUS_LABEL: Record<JobStatus, string> = {
    broadcasting: "Diffusion en cours",
    open: "Ouvert",
    assigned: "Complet",
    cancelled: "Annulé",
    expired: "Expiré",
    draft: "Brouillon",
    published: "Publié",
    in_progress: "En cours",
    completed: "Terminé",
    disputed: "En litige",
};

export const JOB_STATUS_TONE: Record<JobStatus, string> = {
    broadcasting: "bg-sky-50 text-sky-800",
    open: "bg-emerald-50 text-emerald-800",
    assigned: "bg-brand text-on-brand",
    cancelled: "bg-red-50 text-red-700",
    expired: "bg-soft text-muted",
    draft: "bg-soft text-muted",
    published: "bg-emerald-50 text-emerald-800",
    in_progress: "bg-amber-50 text-amber-800",
    completed: "bg-ink text-paper",
    disputed: "bg-amber-50 text-amber-800",
};

/** Statuses a bara can actually have (the others are reserved). */
export const JOB_STATUS_FILTERS: JobStatus[] = ["broadcasting", "open", "assigned", "in_progress", "completed", "cancelled", "expired"];

export const PAY_UNIT_LABEL: Record<PayUnit, string> = {
    forfait: "pour la mission",
    heure: "par heure",
    jour: "par jour",
};

/** "5 000 FCFA pour la mission" */
export const formatPay = (amount: number, unit: PayUnit) => `${formatFCFA(amount)} ${PAY_UNIT_LABEL[unit]}`;

export const REPORT_REASON_LABEL: Record<ReportReason, string> = {
    no_show: "Ne s'est pas présenté",
    unpaid: "N'a pas payé",
    fake_job: "Annonce fausse ou trompeuse",
    inappropriate: "Comportement déplacé",
    unsafe: "Travail dangereux ou illégal",
    other: "Autre",
};

export const REPORT_STATUS_LABEL: Record<ReportStatus, string> = {
    open: "À traiter",
    resolved: "Traité",
    dismissed: "Classé sans suite",
};

export const REPORT_STATUS_TONE: Record<ReportStatus, string> = {
    open: "bg-amber-50 text-amber-800",
    resolved: "bg-emerald-50 text-emerald-800",
    dismissed: "bg-soft text-muted",
};

export const COMMUNE_LABEL: Record<Commune, string> = {
    abobo: "Abobo",
    adjame: "Adjamé",
    anyama: "Anyama",
    attecoube: "Attécoubé",
    bingerville: "Bingerville",
    cocody: "Cocody",
    koumassi: "Koumassi",
    marcory: "Marcory",
    plateau: "Plateau",
    port_bouet: "Port-Bouët",
    songon: "Songon",
    treichville: "Treichville",
    yopougon: "Yopougon",
};

/** "Cocody, Angré" (either part may be missing on a profile). */
export const formatPlace = (commune: Commune | null | undefined, quartier: string | null | undefined) =>
    [commune ? COMMUNE_LABEL[commune] : null, quartier].filter(Boolean).join(", ");

export const REVIEW_ISSUE_LABEL: Record<ReviewIssue, string> = {
    late: "En retard",
    no_show: "N'est pas venu",
    poor_work: "Travail mal fait",
    left_early: "Parti avant la fin",
    rude: "Comportement déplacé",
    unpaid: "N'a pas payé",
    paid_less: "A payé moins que prévu",
    job_differs: "Travail différent de l'annonce",
    unsafe: "Conditions dangereuses",
};

/** 4.5 -> "4,5" ; no review yet -> "Nouveau". */
export const formatRating = (avg: number | null | undefined) =>
    avg === null || avg === undefined ? "Nouveau" : avg.toLocaleString("fr-FR", { minimumFractionDigits: 1, maximumFractionDigits: 1 });
