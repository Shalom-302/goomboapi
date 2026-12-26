"use client";

import { ChevronLeft, ChevronRight, EyeOff } from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { Badge, Card, Drawer, EmptyState, field } from "@/components/admin/ui";
import { Button } from "@/components/ui/button";
import { apiErrorMessage } from "@/lib/api/client";
import { COMMUNE_LABEL, formatDate, formatPay, JOB_STATUS_LABEL, JOB_STATUS_TONE, REPORT_STATUS_LABEL, REPORT_STATUS_TONE } from "@/lib/format";
import { categoryImage } from "@/lib/category-image";
import { cn } from "@/lib/utils/cn";
import type { AdminJob, JobStatus, ReportStatus } from "@/types/goombo";

// GOOMBO blocks shared by several back-office pages, built on components/admin/ui.tsx.

/** Loading skeleton, error with retry, or the empty state: the three states of every list. */
export function ListState({
    isLoading,
    error,
    isEmpty,
    onRetry,
    emptyTitle,
    emptyHint,
}: {
    isLoading: boolean;
    error: unknown;
    isEmpty: boolean;
    onRetry: () => void;
    emptyTitle: string;
    emptyHint?: string;
}) {
    if (isLoading) {
        return (
            <div className="space-y-3" aria-busy="true">
                {[0, 1, 2].map((i) => (
                    <div key={i} className="h-20 animate-pulse rounded-3xl bg-soft" />
                ))}
            </div>
        );
    }
    if (error) {
        return (
            <div className="rounded-3xl border border-dashed border-line px-6 py-10 text-center">
                <p className="font-display font-semibold">Chargement impossible</p>
                <p className="mt-1 text-sm text-muted">{apiErrorMessage(error)}</p>
                <Button variant="outline" size="sm" className="mt-4" onClick={onRetry}>
                    Réessayer
                </Button>
            </div>
        );
    }
    if (isEmpty) return <EmptyState title={emptyTitle} hint={emptyHint} />;
    return null;
}

export function Pagination({ page, totalPages, total, onPage }: { page: number; totalPages: number; total: number; onPage: (page: number) => void }) {
    if (totalPages <= 1) return <p className="mt-4 text-sm text-muted">{total} résultat{total > 1 ? "s" : ""}</p>;
    return (
        <div className="mt-4 flex items-center justify-between gap-3">
            <p className="text-sm text-muted">
                Page {page} sur {totalPages} · {total} résultats
            </p>
            <div className="flex gap-2">
                <Button variant="outline" size="sm" disabled={page <= 1} onClick={() => onPage(page - 1)} aria-label="Page précédente">
                    <ChevronLeft /> <span className="hidden sm:inline">Précédent</span>
                </Button>
                <Button variant="outline" size="sm" disabled={page >= totalPages} onClick={() => onPage(page + 1)} aria-label="Page suivante">
                    <span className="hidden sm:inline">Suivant</span> <ChevronRight />
                </Button>
            </div>
        </div>
    );
}

/** A row of filter chips; `value` undefined is the "all" chip. */
export function Chips<T extends string>({
    options,
    value,
    onChange,
    label,
}: {
    options: { value: T | undefined; label: string }[];
    value: T | undefined;
    onChange: (value: T | undefined) => void;
    label: string;
}) {
    return (
        <div role="group" aria-label={label} className="flex gap-2 overflow-x-auto scrollbar-hide">
            {options.map((o) => (
                <button
                    key={o.value ?? "all"}
                    type="button"
                    aria-pressed={value === o.value}
                    onClick={() => onChange(o.value)}
                    className={cn(
                        "h-9 shrink-0 cursor-pointer rounded-full border px-4 text-sm font-medium transition",
                        value === o.value ? "border-brand bg-brand text-on-brand" : "border-line bg-surface text-ink/75 hover:border-brand hover:text-ink",
                    )}
                >
                    {o.label}
                </button>
            ))}
        </div>
    );
}

export function JobStatusBadge({ status, hidden }: { status: JobStatus; hidden?: boolean }) {
    return (
        <span className="inline-flex flex-wrap gap-1.5">
            <Badge tone={JOB_STATUS_TONE[status]}>{JOB_STATUS_LABEL[status]}</Badge>
            {hidden && (
                <Badge tone="bg-red-50 text-red-700">
                    <EyeOff className="mr-1 size-3.5" /> Masqué
                </Badge>
            )}
        </span>
    );
}

export function ReportStatusBadge({ status }: { status: ReportStatus }) {
    return <Badge tone={REPORT_STATUS_TONE[status]}>{REPORT_STATUS_LABEL[status]}</Badge>;
}

/** A bara as a tappable card: used by the list and by a member's file. */
export function JobCard({ job, showOwner = true }: { job: AdminJob; showOwner?: boolean }) {
    return (
        <Link href={`/admin/jobs/${job.id}`} className="flex gap-3 rounded-3xl bg-surface p-4 shadow-soft transition hover:shadow-lift">
            {/* The list carries no photo: the picture of the category stands for the bara. */}
            <img src={categoryImage(job.category.slug)} alt="" loading="lazy" className="size-16 shrink-0 rounded-2xl bg-soft object-cover sm:size-20" />
            <div className="min-w-0 flex-1">
            <div className="flex flex-wrap items-start justify-between gap-2">
                <p className="min-w-0 font-display font-semibold">{job.title}</p>
                <JobStatusBadge status={job.status} hidden={job.is_hidden} />
            </div>
            <p className="mt-1 text-sm text-muted">
                {job.category.name} · {COMMUNE_LABEL[job.commune]}, {job.quartier}
                {showOwner && <> · par {job.owner.full_name}</>}
            </p>
            <div className="mt-2 flex flex-wrap gap-x-4 gap-y-1 text-sm">
                <span className="font-semibold">{formatPay(job.pay_amount, job.pay_unit)}</span>
                <span>
                    {job.accepted_count} / {job.workers_needed} place{job.workers_needed > 1 ? "s" : ""} prise{job.accepted_count > 1 ? "s" : ""}
                </span>
                <span className="text-muted">Prévu le {formatDate(job.scheduled_at)}</span>
            </div>
            </div>
        </Link>
    );
}

/** Drawer asking for the mandatory reason of a moderation action (5..300 characters). */
export function ReasonDrawer({
    title,
    hint,
    confirmLabel,
    pending,
    onClose,
    onConfirm,
}: {
    title: string;
    hint: string;
    confirmLabel: string;
    pending: boolean;
    onClose: () => void;
    onConfirm: (reason: string) => void;
}) {
    const [reason, setReason] = useState("");
    const valid = reason.trim().length >= 5;
    return (
        <Drawer title={title} onClose={onClose}>
            <form
                className="mt-6 space-y-4"
                onSubmit={(e) => {
                    e.preventDefault();
                    if (valid) onConfirm(reason.trim());
                }}
            >
                <p className="text-sm text-muted">{hint}</p>
                <label className="block text-sm font-medium">
                    Motif
                    <textarea
                        required
                        minLength={5}
                        maxLength={300}
                        rows={4}
                        value={reason}
                        onChange={(e) => setReason(e.target.value)}
                        className={cn(field, "h-auto py-2.5")}
                    />
                </label>
                <div className="flex gap-2">
                    <Button type="submit" variant="danger" loading={pending} disabled={!valid}>
                        {confirmLabel}
                    </Button>
                    <Button type="button" variant="ghost" onClick={onClose}>
                        Annuler
                    </Button>
                </div>
            </form>
        </Drawer>
    );
}

export function Stat({ label, value, hint, href, alert }: { label: string; value: string | number; hint?: string; href?: string; alert?: boolean }) {
    const body = (
        <Card className={cn("h-full", alert && "ring-2 ring-amber-300", href && "transition hover:shadow-lift")}>
            <p className="text-sm text-muted">{label}</p>
            <p className="mt-1 font-display text-3xl font-bold tabular-nums">{value}</p>
            {hint && <p className="mt-1 text-xs text-muted">{hint}</p>}
        </Card>
    );
    return href ? <Link href={href}>{body}</Link> : body;
}

/** Label / value line of a file. */
export function Info({ label, children }: { label: string; children: React.ReactNode }) {
    return (
        <div className="flex flex-wrap justify-between gap-x-4 gap-y-0.5 border-b border-line py-2.5 text-sm last:border-b-0">
            <dt className="text-muted">{label}</dt>
            <dd className="text-right font-medium">{children}</dd>
        </div>
    );
}
