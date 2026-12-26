"use client";

import { useQuery } from "@tanstack/react-query";
import { CircleCheckBig } from "lucide-react";
import { ListState, Stat } from "@/components/admin/blocks";
import { PageHeader } from "@/components/admin/ui";
import { formatRating } from "@/lib/format";
import { backofficeApi } from "@/services/backoffice";

export default function AdminDashboardPage() {
    const { data: s, isLoading, error, refetch } = useQuery({ queryKey: ["admin-stats"], queryFn: backofficeApi.stats });

    return (
        <div>
            <PageHeader title="Tableau de bord" hint="Les bara terminés d'abord, puis ce qui demande une action, puis l'activité." />
            <div className="mt-6">
                <ListState isLoading={isLoading} error={error} isEmpty={false} onRetry={refetch} emptyTitle="" />
                {s && (
                    <div className="space-y-8">
                        <section className="rounded-3xl bg-brand p-6 text-on-brand shadow-soft md:p-8">
                            <p className="flex items-center gap-2 text-sm font-medium opacity-90">
                                <CircleCheckBig className="size-4" /> Bara terminés
                            </p>
                            <p className="mt-2 font-display text-5xl font-bold tabular-nums md:text-6xl">{s.jobs_completed}</p>
                            <p className="mt-3 text-sm opacity-90">
                                {s.completion_rate_percent} % des bara dont la date est passée (hors annulés) ont été menés au bout · {s.jobs_in_progress}{" "}
                                en cours en ce moment
                            </p>
                        </section>

                        <section>
                            <h2 className="text-sm font-semibold uppercase tracking-wide text-muted">À suivre</h2>
                            <div className="mt-3 grid grid-cols-2 gap-3 lg:grid-cols-4">
                                <Stat label="Signalements à traiter" value={s.reports_open} href="/admin/reports" alert={s.reports_open > 0} />
                                <Stat label="Comptes suspendus" value={s.users_suspended} href="/admin/users" />
                                <Stat label="Goomboistes disponibles" value={s.available_now} hint="En ce moment" />
                                <Stat label="Bara ouverts" value={s.jobs_open} hint="En diffusion ou ouverts" href="/admin/jobs" />
                            </div>
                        </section>

                        <section>
                            <h2 className="text-sm font-semibold uppercase tracking-wide text-muted">Confiance</h2>
                            <div className="mt-3 grid grid-cols-2 gap-3 lg:grid-cols-4">
                                <Stat
                                    label="Note moyenne"
                                    value={s.rating_avg_global === null ? "—" : `${formatRating(s.rating_avg_global)} / 5`}
                                    hint="Tous les avis, goomboistes et goombosends"
                                />
                                <Stat label="Avis donnés" value={s.reviews_total} />
                                <Stat label="Taux de remplissage" value={`${s.fill_rate_percent} %`} hint="Bara complets sur bara non annulés" />
                                <Stat
                                    label="Première acceptation"
                                    value={s.avg_first_candidate_minutes === null ? "—" : `${s.avg_first_candidate_minutes} min`}
                                    hint="Délai moyen après la publication"
                                />
                            </div>
                        </section>

                        <section>
                            <h2 className="text-sm font-semibold uppercase tracking-wide text-muted">Activité</h2>
                            <div className="mt-3 grid grid-cols-2 gap-3 lg:grid-cols-4">
                                <Stat label="Membres" value={s.users_total} hint="Goomboistes et goombosends" href="/admin/users" />
                                <Stat label="Bara publiés" value={s.jobs_total} href="/admin/jobs" />
                                <Stat label="Acceptations" value={s.candidates_total} hint="Bara pris par un goomboiste" />
                                <Stat label="Bara en cours" value={s.jobs_in_progress} />
                                <Stat label="Bara complets" value={s.jobs_assigned} hint="Toutes les places prises, pas encore démarrés" />
                                <Stat label="Bara annulés" value={s.jobs_cancelled} />
                                <Stat label="Bara expirés" value={s.jobs_expired} />
                            </div>
                        </section>
                    </div>
                )}
            </div>
        </div>
    );
}
