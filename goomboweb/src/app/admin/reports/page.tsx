"use client";

import { keepPreviousData, useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import Link from "next/link";
import { usePathname, useRouter, useSearchParams } from "next/navigation";
import { Suspense, useState } from "react";
import { toast } from "sonner";
import { Chips, Info, JobStatusBadge, ListState, Pagination, ReportStatusBadge } from "@/components/admin/blocks";
import { Badge, Drawer, field, PageHeader } from "@/components/admin/ui";
import { Button } from "@/components/ui/button";
import { apiErrorMessage } from "@/lib/api/client";
import { formatDate, REPORT_REASON_LABEL, REPORT_STATUS_LABEL } from "@/lib/format";
import { cn } from "@/lib/utils/cn";
import { backofficeApi } from "@/services/backoffice";
import type { AdminReport, ReportReason, ReportStatus } from "@/types/goombo";

const STATUS_FILTERS: { value: ReportStatus | undefined; label: string }[] = [
    { value: undefined, label: "Tous" },
    ...(Object.keys(REPORT_STATUS_LABEL) as ReportStatus[]).map((value) => ({ value, label: REPORT_STATUS_LABEL[value] })),
];

export default function AdminReportsPage() {
    // useSearchParams needs a Suspense boundary for the production build.
    return (
        <Suspense>
            <Reports />
        </Suspense>
    );
}

function Reports() {
    const router = useRouter();
    const pathname = usePathname();
    const params = useSearchParams();
    // The open file lives in the URL (?id=12) so that a member's file can link to it.
    const openId = Number(params.get("id")) || null;
    const open = (id: number | null) => router.replace(id ? `${pathname}?id=${id}` : pathname, { scroll: false });

    const [status, setStatus] = useState<ReportStatus | undefined>();
    const [reason, setReason] = useState<ReportReason | "">("");
    const [page, setPage] = useState(1);

    const { data, isLoading, error, refetch } = useQuery({
        queryKey: ["admin-reports", { status, reason, page }],
        queryFn: () => backofficeApi.reports({ status, reason: reason || undefined, page }),
        placeholderData: keepPreviousData,
    });

    return (
        <div>
            <PageHeader title="Signalements" hint="Ceux à traiter viennent en premier. Chaque décision s'accompagne d'une note, gardée avec le signalement." />

            <div className="mt-6 grid gap-3 sm:grid-cols-[1fr_auto] sm:items-center">
                <Chips
                    label="Filtrer par statut"
                    options={STATUS_FILTERS}
                    value={status}
                    onChange={(value) => {
                        setStatus(value);
                        setPage(1);
                    }}
                />
                <select
                    aria-label="Motif"
                    value={reason}
                    onChange={(e) => {
                        setReason(e.target.value as ReportReason | "");
                        setPage(1);
                    }}
                    className={cn(field, "mt-0 sm:w-64")}
                >
                    <option value="">Tous les motifs</option>
                    {(Object.keys(REPORT_REASON_LABEL) as ReportReason[]).map((r) => (
                        <option key={r} value={r}>
                            {REPORT_REASON_LABEL[r]}
                        </option>
                    ))}
                </select>
            </div>

            <div className="mt-4">
                <ListState
                    isLoading={isLoading}
                    error={error}
                    isEmpty={data?.items.length === 0}
                    onRetry={refetch}
                    emptyTitle="Aucun signalement"
                    emptyHint={status === "open" ? "Tout est traité." : "Rien ne correspond à ces filtres."}
                />
                {data && data.items.length > 0 && (
                    <>
                        <ul className="space-y-3">
                            {data.items.map((r) => (
                                <li key={r.id}>
                                    <button
                                        type="button"
                                        onClick={() => open(r.id)}
                                        className="block w-full cursor-pointer rounded-3xl bg-surface p-4 text-left shadow-soft transition hover:shadow-lift"
                                    >
                                        <div className="flex flex-wrap items-start justify-between gap-2">
                                            <p className="font-display font-semibold">{REPORT_REASON_LABEL[r.reason]}</p>
                                            <ReportStatusBadge status={r.status} />
                                        </div>
                                        <p className="mt-1 text-sm text-muted">{targetLine(r)}</p>
                                        <p className="mt-2 line-clamp-2 text-sm">{r.details}</p>
                                        <p className="mt-2 text-xs text-muted">
                                            Par {r.reporter.full_name} · {formatDate(r.created_time)}
                                        </p>
                                    </button>
                                </li>
                            ))}
                        </ul>
                        <Pagination page={data.page} totalPages={data.total_pages} total={data.total} onPage={setPage} />
                    </>
                )}
            </div>

            {openId && <ReportDrawer key={openId} id={openId} seed={data?.items.find((r) => r.id === openId)} onClose={() => open(null)} />}
        </div>
    );
}

function targetLine(r: AdminReport): string {
    const parts = [r.target_user ? `Vise ${r.target_user.full_name}` : null, r.job ? `Bara : ${r.job.title}` : null].filter(Boolean);
    return parts.join(" · ");
}

function ReportDrawer({ id, seed, onClose }: { id: number; seed: AdminReport | undefined; onClose: () => void }) {
    const queryClient = useQueryClient();
    const [note, setNote] = useState("");
    const { data: report, isLoading, error, refetch } = useQuery({
        queryKey: ["admin-report", id],
        queryFn: () => backofficeApi.report(id),
        placeholderData: seed,
    });

    const resolve = useMutation({
        mutationFn: (status: "resolved" | "dismissed") => backofficeApi.resolveReport(id, { status, admin_note: note.trim() }),
        onSuccess: (fresh) => {
            queryClient.setQueryData(["admin-report", id], fresh);
            ["admin-reports", "admin-stats", "admin-user", "admin-users"].forEach((key) => queryClient.invalidateQueries({ queryKey: [key] }));
            toast.success(fresh.status === "resolved" ? "Signalement traité" : "Signalement classé sans suite");
            onClose();
        },
        onError: (e) => toast.error(apiErrorMessage(e)),
    });
    const noteOk = note.trim().length >= 5;

    return (
        <Drawer title="Signalement" onClose={onClose}>
            <div className="mt-6">
                <ListState isLoading={isLoading && !report} error={report ? null : error} isEmpty={false} onRetry={refetch} emptyTitle="" />
            </div>
            {report && (
                <div className="space-y-5">
                    <div className="flex flex-wrap items-center gap-2">
                        <Badge>{REPORT_REASON_LABEL[report.reason]}</Badge>
                        <ReportStatusBadge status={report.status} />
                    </div>
                    <p className="rounded-2xl bg-surface p-4 text-sm whitespace-pre-line shadow-soft">{report.details}</p>

                    <dl>
                        <Info label="Reçu le">{formatDate(report.created_time)}</Info>
                        <Info label="Auteur">
                            <Link href={`/admin/users/${report.reporter.id}`} className="text-brand underline-offset-2 hover:underline">
                                {report.reporter.full_name}
                            </Link>
                        </Info>
                        <Info label="Personne visée">
                            {report.target_user ? (
                                <span className="inline-flex flex-wrap items-center justify-end gap-2">
                                    <Link href={`/admin/users/${report.target_user.id}`} className="text-brand underline-offset-2 hover:underline">
                                        {report.target_user.full_name}
                                    </Link>
                                    {!report.target_user.is_active && <Badge tone="bg-red-50 text-red-700">Suspendu</Badge>}
                                </span>
                            ) : (
                                "Aucune"
                            )}
                        </Info>
                        <Info label="Bara visé">
                            {report.job ? (
                                <span className="inline-flex flex-wrap items-center justify-end gap-2">
                                    <Link href={`/admin/jobs/${report.job.id}`} className="text-brand underline-offset-2 hover:underline">
                                        {report.job.title}
                                    </Link>
                                    <JobStatusBadge status={report.job.status} hidden={report.job.is_hidden} />
                                </span>
                            ) : (
                                "Aucun"
                            )}
                        </Info>
                    </dl>

                    {report.status === "open" ? (
                        <form className="space-y-3" onSubmit={(e) => e.preventDefault()}>
                            <p className="text-sm text-muted">
                                Pour suspendre la personne ou masquer le bara, ouvrez sa fiche avec les liens ci-dessus, puis revenez noter votre décision.
                            </p>
                            <label className="block text-sm font-medium">
                                Note de décision
                                <textarea
                                    required
                                    minLength={5}
                                    maxLength={1000}
                                    rows={4}
                                    placeholder="Ce qui a été vérifié et décidé"
                                    value={note}
                                    onChange={(e) => setNote(e.target.value)}
                                    className={cn(field, "h-auto py-2.5")}
                                />
                            </label>
                            <div className="flex flex-wrap gap-2">
                                <Button
                                    type="button"
                                    disabled={!noteOk || resolve.isPending}
                                    loading={resolve.isPending && resolve.variables === "resolved"}
                                    onClick={() => resolve.mutate("resolved")}
                                >
                                    Marquer traité
                                </Button>
                                <Button
                                    type="button"
                                    variant="outline"
                                    disabled={!noteOk || resolve.isPending}
                                    loading={resolve.isPending && resolve.variables === "dismissed"}
                                    onClick={() => resolve.mutate("dismissed")}
                                >
                                    Classer sans suite
                                </Button>
                            </div>
                        </form>
                    ) : (
                        <div className="rounded-2xl bg-soft p-4 text-sm">
                            <p className="font-semibold">
                                {REPORT_STATUS_LABEL[report.status]}
                                {report.resolved_at ? ` le ${formatDate(report.resolved_at)}` : ""}
                            </p>
                            {report.admin_note && <p className="mt-1 whitespace-pre-line">{report.admin_note}</p>}
                        </div>
                    )}
                </div>
            )}
        </Drawer>
    );
}
