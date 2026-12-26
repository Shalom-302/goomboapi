"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { ArrowLeft, Eye, EyeOff, Radio } from "lucide-react";
import Link from "next/link";
import { useParams } from "next/navigation";
import { useState } from "react";
import { toast } from "sonner";
import { Info, JobStatusBadge, ListState, ReasonDrawer } from "@/components/admin/blocks";
import { Card, PageHeader } from "@/components/admin/ui";
import { Button } from "@/components/ui/button";
import { apiErrorMessage, mediaUrl } from "@/lib/api/client";
import { categoryImage } from "@/lib/category-image";
import { COMMUNE_LABEL, formatDate, formatPay } from "@/lib/format";
import { backofficeApi } from "@/services/backoffice";
import type { AdminJobDetail } from "@/types/goombo";

export default function AdminJobPage() {
    const id = Number(useParams<{ id: string }>().id);
    const queryClient = useQueryClient();
    const [hiding, setHiding] = useState(false);
    const { data: job, isLoading, error, refetch } = useQuery({
        queryKey: ["admin-job", id],
        queryFn: () => backofficeApi.job(id),
        enabled: Number.isInteger(id) && id > 0,
    });

    const applied = (message: string) => (fresh: AdminJobDetail) => {
        queryClient.setQueryData(["admin-job", id], fresh);
        queryClient.invalidateQueries({ queryKey: ["admin-jobs"] });
        queryClient.invalidateQueries({ queryKey: ["admin-stats"] });
        toast.success(message);
        setHiding(false);
    };
    const onError = (e: unknown) => toast.error(apiErrorMessage(e));

    const hide = useMutation({ mutationFn: (reason: string) => backofficeApi.hideJob(id, reason), onSuccess: applied("Bara masqué"), onError });
    const unhide = useMutation({ mutationFn: () => backofficeApi.unhideJob(id), onSuccess: applied("Bara réaffiché"), onError });
    const diffuse = useMutation({ mutationFn: () => backofficeApi.diffuseNext(id), onSuccess: applied("Cercle suivant lancé"), onError });

    return (
        <div>
            <Link href="/admin/jobs" className="inline-flex items-center gap-1.5 text-sm font-medium text-muted hover:text-ink">
                <ArrowLeft className="size-4" /> Tous les bara
            </Link>

            <div className="mt-4">
                <ListState isLoading={isLoading} error={error} isEmpty={false} onRetry={refetch} emptyTitle="" />
            </div>

            {job && (
                <>
                    <PageHeader title={job.title} hint={`Publié le ${formatDate(job.created_time)}`}>
                        {job.is_hidden ? (
                            <Button variant="outline" loading={unhide.isPending} onClick={() => unhide.mutate()}>
                                <Eye /> Réafficher
                            </Button>
                        ) : (
                            <Button variant="danger" onClick={() => setHiding(true)}>
                                <EyeOff /> Masquer
                            </Button>
                        )}
                    </PageHeader>
                    <div className="mt-3">
                        <JobStatusBadge status={job.status} hidden={job.is_hidden} />
                    </div>

                    {job.is_hidden && job.hidden_reason && (
                        <p className="mt-4 rounded-2xl bg-red-50 px-4 py-3 text-sm text-red-800">Masqué par la modération : {job.hidden_reason}</p>
                    )}
                    {job.cancel_reason && (
                        <p className="mt-4 rounded-2xl bg-soft px-4 py-3 text-sm">Annulé par le goombosend : {job.cancel_reason}</p>
                    )}

                    <div className="mt-6 grid gap-4 lg:grid-cols-2">
                        <Card>
                            <h2 className="font-display font-semibold">Le bara</h2>
                            <dl className="mt-2">
                                <Info label="Goombosend">
                                    <Link href={`/admin/users/${job.owner.id}`} className="text-brand underline-offset-2 hover:underline">
                                        {job.owner.full_name}
                                    </Link>
                                </Info>
                                <Info label="Catégorie">{job.category.name}</Info>
                                <Info label="Rémunération">{formatPay(job.pay_amount, job.pay_unit)}</Info>
                                <Info label="Prévu le">{formatDate(job.scheduled_at)}</Info>
                                <Info label="Lieu">
                                    {COMMUNE_LABEL[job.commune]}, {job.quartier}
                                </Info>
                                <Info label="Places prises">
                                    {job.accepted_count} / {job.workers_needed}
                                </Info>
                            </dl>
                            <p className="mt-4 text-sm whitespace-pre-line">{job.description}</p>
                            {job.photo_urls.length === 0 && (
                                <figure className="mt-4">
                                    <img src={categoryImage(job.category.slug)} alt="" loading="lazy" className="aspect-[16/9] w-full rounded-2xl bg-soft object-cover" />
                                    <figcaption className="mt-1.5 text-xs text-muted">Aucune photo : image de la catégorie.</figcaption>
                                </figure>
                            )}
                            {job.photo_urls.length > 0 && (
                                <div className="mt-4 grid grid-cols-4 gap-2">
                                    {job.photo_urls.map((url) => (
                                        <a key={url} href={mediaUrl(url)} target="_blank" rel="noreferrer" className="aspect-square overflow-hidden rounded-2xl bg-soft">
                                            <img src={mediaUrl(url)} alt="Photo du bara" loading="lazy" className="size-full object-cover" />
                                        </a>
                                    ))}
                                </div>
                            )}
                        </Card>

                        <Card>
                            <div className="flex flex-wrap items-center justify-between gap-2">
                                <h2 className="font-display font-semibold">Diffusion</h2>
                                {job.status === "broadcasting" && !job.is_hidden && (
                                    <Button
                                        size="sm"
                                        variant="outline"
                                        loading={diffuse.isPending}
                                        onClick={() => window.confirm("Lancer le cercle suivant maintenant, sans attendre le délai ?") && diffuse.mutate()}
                                    >
                                        <Radio /> Forcer le cercle suivant
                                    </Button>
                                )}
                            </div>
                            <dl className="mt-2">
                                <Info label="Cercle atteint">{job.diffusion.circle === 0 ? "Aucun" : job.diffusion.circle}</Info>
                                <Info label="Rayon courant">{job.diffusion.radius_km} km</Info>
                                <Info label="Prochain cercle">{job.diffusion.next_at ? formatDate(job.diffusion.next_at) : "Aucun prévu"}</Info>
                            </dl>
                            {job.diffusion.circles.length === 0 ? (
                                <p className="mt-4 text-sm text-muted">Aucun goomboiste notifié pour l&apos;instant.</p>
                            ) : (
                                <table className="mt-4 w-full text-sm">
                                    <thead>
                                        <tr className="text-left text-muted">
                                            <th className="py-2 font-medium">Cercle</th>
                                            <th className="py-2 text-right font-medium">Goomboistes notifiés</th>
                                        </tr>
                                    </thead>
                                    <tbody>
                                        {job.diffusion.circles.map((c) => (
                                            <tr key={c.circle} className="border-t border-line">
                                                <td className="py-2">Cercle {c.circle}</td>
                                                <td className="py-2 text-right font-semibold tabular-nums">{c.notified}</td>
                                            </tr>
                                        ))}
                                    </tbody>
                                </table>
                            )}
                        </Card>
                    </div>
                </>
            )}

            {hiding && (
                <ReasonDrawer
                    title="Masquer ce bara"
                    hint="Le bara disparaît des recherches et de la diffusion. Le goombosend est prévenu, avec ce motif."
                    confirmLabel="Masquer le bara"
                    pending={hide.isPending}
                    onClose={() => setHiding(false)}
                    onConfirm={(reason) => hide.mutate(reason)}
                />
            )}
        </div>
    );
}
