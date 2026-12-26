"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { ArrowLeft, Ban, RotateCcw, Star } from "lucide-react";
import Link from "next/link";
import { useParams } from "next/navigation";
import { useState } from "react";
import { toast } from "sonner";
import { Avatar } from "@/components/admin/avatar";
import { Info, JobCard, ListState, ReasonDrawer, ReportStatusBadge } from "@/components/admin/blocks";
import { Badge, Card } from "@/components/admin/ui";
import { Button } from "@/components/ui/button";
import { apiErrorMessage } from "@/lib/api/client";
import { formatDate, formatDay, formatPhone, formatPlace, formatRating, REPORT_REASON_LABEL, REVIEW_ISSUE_LABEL } from "@/lib/format";
import { cn } from "@/lib/utils/cn";
import { backofficeApi } from "@/services/backoffice";
import type { AdminJob, AdminUserDetail } from "@/types/goombo";

export default function AdminUserPage() {
    const id = Number(useParams<{ id: string }>().id);
    const queryClient = useQueryClient();
    const [suspending, setSuspending] = useState(false);
    const { data: user, isLoading, error, refetch } = useQuery({
        queryKey: ["admin-user", id],
        queryFn: () => backofficeApi.user(id),
        enabled: Number.isInteger(id) && id > 0,
    });

    const applied = (message: string) => (fresh: AdminUserDetail) => {
        queryClient.setQueryData(["admin-user", id], fresh);
        // A suspension also hides the member's open bara and ends their availability.
        ["admin-users", "admin-stats", "admin-jobs", "admin-job"].forEach((key) => queryClient.invalidateQueries({ queryKey: [key] }));
        toast.success(message);
        setSuspending(false);
    };
    const onError = (e: unknown) => toast.error(apiErrorMessage(e));
    const suspend = useMutation({ mutationFn: (reason: string) => backofficeApi.suspendUser(id, reason), onSuccess: applied("Compte suspendu"), onError });
    const reactivate = useMutation({ mutationFn: () => backofficeApi.reactivateUser(id), onSuccess: applied("Compte réactivé"), onError });

    return (
        <div>
            <Link href="/admin/users" className="inline-flex items-center gap-1.5 text-sm font-medium text-muted hover:text-ink">
                <ArrowLeft className="size-4" /> Tous les membres
            </Link>

            <div className="mt-4">
                <ListState isLoading={isLoading} error={error} isEmpty={false} onRetry={refetch} emptyTitle="" />
            </div>

            {user && (
                <>
                    <div className="flex flex-wrap items-start justify-between gap-4">
                        <div className="flex min-w-0 items-center gap-4">
                            <Avatar name={user.full_name} photoUrl={user.photo_url} className="size-16 text-xl" />
                            <div className="min-w-0">
                                <h1 className="text-2xl font-bold">{user.full_name}</h1>
                                <div className="mt-1 flex flex-wrap gap-1.5">
                                    {user.is_active ? <Badge tone="bg-emerald-50 text-emerald-800">Compte actif</Badge> : <Badge tone="bg-red-50 text-red-700">Suspendu</Badge>}
                                    {user.is_available && <Badge tone="bg-sky-50 text-sky-800">Disponible en ce moment</Badge>}
                                </div>
                            </div>
                        </div>
                        {user.is_active ? (
                            <Button variant="danger" onClick={() => setSuspending(true)}>
                                <Ban /> Suspendre
                            </Button>
                        ) : (
                            <Button
                                variant="outline"
                                loading={reactivate.isPending}
                                onClick={() => window.confirm(`Réactiver le compte de ${user.full_name} ?`) && reactivate.mutate()}
                            >
                                <RotateCcw /> Réactiver
                            </Button>
                        )}
                    </div>

                    {!user.is_active && (
                        <p className="mt-4 rounded-2xl bg-red-50 px-4 py-3 text-sm text-red-800">
                            Compte suspendu{user.suspended_reason ? ` : ${user.suspended_reason}` : "."} La réactivation rétablit la connexion ; ses bara
                            masqués le restent jusqu&apos;à ce que vous les réaffichiez un par un.
                        </p>
                    )}

                    <div className="mt-6 grid grid-cols-2 gap-3 lg:grid-cols-4">
                        <Figure label="Note moyenne" value={formatRating(user.rating_avg)} hint={`${user.rating_count} avis`} star={user.rating_avg !== null} />
                        <Figure label="Bara réalisés" value={user.jobs_done} hint="Menés jusqu'au bout" />
                        <Figure label="Bara publiés" value={user.jobs_published} hint="Comme goombosend" />
                        <Figure label="Bara acceptés" value={user.jobs_accepted} hint="Comme goomboiste" />
                    </div>

                    <div className="mt-4 grid gap-4 lg:grid-cols-2">
                        <Card>
                            <h2 className="font-display font-semibold">Profil</h2>
                            <dl className="mt-2">
                                <Info label="Téléphone">{formatPhone(user.phone) || "—"}</Info>
                                <Info label="Commune et quartier">{formatPlace(user.commune, user.quartier) || "Non renseigné"}</Info>
                                <Info label="Membre depuis">{formatDay(user.member_since)}</Info>
                                <Info label="Dernière connexion">{user.last_login_time ? formatDate(user.last_login_time) : "Jamais"}</Info>
                                <Info label="Signalements le visant">{user.reports_against}</Info>
                            </dl>
                            {user.bio && <p className="mt-4 text-sm whitespace-pre-line">{user.bio}</p>}
                            {user.skills.length > 0 && (
                                <div className="mt-4 flex flex-wrap gap-1.5">
                                    {user.skills.map((s) => (
                                        <Badge key={s.id}>{s.name}</Badge>
                                    ))}
                                </div>
                            )}
                        </Card>

                        <Card>
                            <h2 className="font-display font-semibold">Signalements le visant</h2>
                            {user.reports.length === 0 ? (
                                <p className="mt-3 text-sm text-muted">Aucun signalement.</p>
                            ) : (
                                <ul className="mt-3 space-y-3">
                                    {user.reports.map((r) => (
                                        <li key={r.id}>
                                            <Link href={`/admin/reports?id=${r.id}`} className="block rounded-2xl border border-line p-3 transition hover:border-brand">
                                                <div className="flex flex-wrap items-center justify-between gap-2">
                                                    <p className="text-sm font-semibold">{REPORT_REASON_LABEL[r.reason]}</p>
                                                    <ReportStatusBadge status={r.status} />
                                                </div>
                                                <p className="mt-1 line-clamp-2 text-sm text-muted">{r.details}</p>
                                                <p className="mt-1 text-xs text-muted">
                                                    Par {r.reporter.full_name} · {formatDate(r.created_time)}
                                                </p>
                                            </Link>
                                        </li>
                                    ))}
                                </ul>
                            )}
                        </Card>
                    </div>

                    <section className="mt-8">
                        <h2 className="font-display text-lg font-semibold">Derniers avis reçus</h2>
                        {user.reviews.length === 0 ? (
                            <p className="mt-3 text-sm text-muted">Aucun avis pour le moment.</p>
                        ) : (
                            <ul className="mt-3 grid gap-3 lg:grid-cols-2">
                                {user.reviews.map((r) => (
                                    <li key={r.id} className="rounded-3xl bg-surface p-4 shadow-soft">
                                        <div className="flex flex-wrap items-center justify-between gap-2">
                                            <Stars rating={r.rating} />
                                            <p className="text-xs text-muted">{formatDay(r.created_time)}</p>
                                        </div>
                                        <p className="mt-2 text-sm">
                                            <Link href={`/admin/users/${r.author.id}`} className="font-semibold hover:underline">
                                                {r.author.full_name}
                                            </Link>{" "}
                                            <span className="text-muted">sur</span>{" "}
                                            <Link href={`/admin/jobs/${r.job_id}`} className="font-medium hover:underline">
                                                {r.job_title}
                                            </Link>
                                        </p>
                                        {r.issues.length > 0 && (
                                            <div className="mt-2 flex flex-wrap gap-1.5">
                                                {r.issues.map((issue) => (
                                                    <Badge key={issue} tone="bg-amber-50 text-amber-800">
                                                        {REVIEW_ISSUE_LABEL[issue]}
                                                    </Badge>
                                                ))}
                                            </div>
                                        )}
                                        {r.comment && <p className="mt-2 text-sm whitespace-pre-line text-ink/80">{r.comment}</p>}
                                    </li>
                                ))}
                            </ul>
                        )}
                    </section>

                    <JobSection title="Derniers bara publiés" empty="Aucun bara publié." jobs={user.recent_jobs} showOwner={false} />
                    <JobSection title="Derniers bara acceptés" empty="Aucun bara accepté." jobs={user.recent_accepted} />
                </>
            )}

            {suspending && user && (
                <ReasonDrawer
                    title={`Suspendre ${user.full_name}`}
                    hint="La personne ne peut plus se connecter, sa disponibilité est terminée et ses bara ouverts sont masqués. Elle est prévenue."
                    confirmLabel="Suspendre le compte"
                    pending={suspend.isPending}
                    onClose={() => setSuspending(false)}
                    onConfirm={(reason) => suspend.mutate(reason)}
                />
            )}
        </div>
    );
}

function Figure({ label, value, hint, star }: { label: string; value: string | number; hint: string; star?: boolean }) {
    return (
        <Card>
            <p className="text-sm text-muted">{label}</p>
            <p className="mt-1 flex items-center gap-1.5 font-display text-2xl font-bold tabular-nums">
                {star && <Star className="size-5 fill-amber-400 text-amber-400" />}
                {value}
            </p>
            <p className="mt-1 text-xs text-muted">{hint}</p>
        </Card>
    );
}

function Stars({ rating }: { rating: number }) {
    return (
        <span className="inline-flex gap-0.5" role="img" aria-label={`${rating} sur 5`}>
            {[1, 2, 3, 4, 5].map((n) => (
                <Star key={n} className={cn("size-4", n <= rating ? "fill-amber-400 text-amber-400" : "text-line")} />
            ))}
        </span>
    );
}

function JobSection({ title, empty, jobs, showOwner = true }: { title: string; empty: string; jobs: AdminJob[]; showOwner?: boolean }) {
    return (
        <section className="mt-8">
            <h2 className="font-display text-lg font-semibold">{title}</h2>
            {jobs.length === 0 ? (
                <p className="mt-3 text-sm text-muted">{empty}</p>
            ) : (
                <ul className="mt-3 grid gap-3 lg:grid-cols-2">
                    {jobs.map((job) => (
                        <li key={job.id}>
                            <JobCard job={job} showOwner={showOwner} />
                        </li>
                    ))}
                </ul>
            )}
        </section>
    );
}
