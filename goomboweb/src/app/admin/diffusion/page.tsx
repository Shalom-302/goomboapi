"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { toast } from "sonner";
import { ListState } from "@/components/admin/blocks";
import { Card, field, PageHeader } from "@/components/admin/ui";
import { Button } from "@/components/ui/button";
import { apiErrorMessage } from "@/lib/api/client";
import { backofficeApi } from "@/services/backoffice";
import type { DiffusionSetting } from "@/types/goombo";

export default function AdminDiffusionPage() {
    const { data, isLoading, error, refetch } = useQuery({ queryKey: ["admin-diffusion"], queryFn: backofficeApi.diffusionSettings });

    return (
        <div>
            <PageHeader
                title="Diffusion"
                hint="Comment un bara est proposé aux goomboistes disponibles : d'abord aux plus proches, puis de plus en plus loin. Les changements s'appliquent aux prochains cercles."
            />
            <div className="mt-6">
                <ListState isLoading={isLoading} error={error} isEmpty={false} onRetry={refetch} emptyTitle="" />
                {data && <SettingsForm key={JSON.stringify(data)} initial={data} />}
            </div>
        </div>
    );
}

type Draft = { first: string; radius: string; delay: string; steps: string };

/** Same bounds as the server (contract §4, DiffusionSetting): the French error, or the value to send. */
function parse(draft: Draft): { error: string } | { value: DiffusionSetting } {
    const int = (s: string) => (/^\d+$/.test(s.trim()) ? Number(s.trim()) : NaN);
    const first = int(draft.first);
    const radius = int(draft.radius);
    const delay = int(draft.delay);
    if (!(first >= 1 && first <= 50)) return { error: "Le premier cercle compte entre 1 et 50 goomboistes." };
    if (!(radius >= 1 && radius <= 50)) return { error: "Le rayon initial va de 1 à 50 km." };
    if (!(delay >= 5 && delay <= 86400)) return { error: "Le délai entre deux cercles va de 5 secondes à 24 heures (86 400 s)." };
    const parts = draft.steps
        .split(/[\s,;]+/)
        .map((s) => s.trim())
        .filter(Boolean);
    if (parts.length > 4) return { error: "Quatre rayons d'élargissement au plus." };
    const steps = parts.map(int);
    let previous = radius;
    for (const step of steps) {
        if (Number.isNaN(step)) return { error: "Les rayons d'élargissement sont des nombres entiers de kilomètres, séparés par des virgules." };
        if (step <= previous) return { error: "Les rayons d'élargissement doivent être strictement croissants et supérieurs au rayon initial." };
        if (step > 100) return { error: "Un rayon d'élargissement ne dépasse pas 100 km." };
        previous = step;
    }
    return { value: { first_circle_size: first, initial_radius_km: radius, circle_delay_seconds: delay, radius_steps_km: steps } };
}

function SettingsForm({ initial }: { initial: DiffusionSetting }) {
    const queryClient = useQueryClient();
    const [draft, setDraft] = useState<Draft>({
        first: String(initial.first_circle_size),
        radius: String(initial.initial_radius_km),
        delay: String(initial.circle_delay_seconds),
        steps: initial.radius_steps_km.join(", "),
    });
    const parsed = parse(draft);
    const save = useMutation({
        mutationFn: (value: DiffusionSetting) => backofficeApi.updateDiffusionSettings(value),
        onSuccess: (fresh) => {
            queryClient.setQueryData(["admin-diffusion"], fresh);
            toast.success("Réglages enregistrés");
        },
        onError: (e) => toast.error(apiErrorMessage(e)),
    });
    const set = (key: keyof Draft) => (e: React.ChangeEvent<HTMLInputElement>) => setDraft({ ...draft, [key]: e.target.value });

    return (
        <div className="grid gap-4 lg:grid-cols-[minmax(0,1fr)_22rem]">
            <Card>
                <form
                    className="space-y-5"
                    onSubmit={(e) => {
                        e.preventDefault();
                        if ("value" in parsed) save.mutate(parsed.value);
                    }}
                >
                    <label className="block text-sm font-medium">
                        Taille du premier cercle
                        <input inputMode="numeric" value={draft.first} onChange={set("first")} className={field} />
                        <span className="mt-1 block text-xs font-normal text-muted">
                            Nombre de goomboistes, les plus proches, prévenus dès la publication (1 à 50).
                        </span>
                    </label>
                    <label className="block text-sm font-medium">
                        Rayon initial (km)
                        <input inputMode="numeric" value={draft.radius} onChange={set("radius")} className={field} />
                        <span className="mt-1 block text-xs font-normal text-muted">
                            Distance maximale des deux premiers cercles (1 à 50 km). C&apos;est aussi le rayon annoncé au goomboiste disponible.
                        </span>
                    </label>
                    <label className="block text-sm font-medium">
                        Délai entre deux cercles (secondes)
                        <input inputMode="numeric" value={draft.delay} onChange={set("delay")} className={field} />
                        <span className="mt-1 block text-xs font-normal text-muted">
                            Temps laissé à un cercle pour accepter avant d&apos;élargir (5 à 86 400 s ; 300 = 5 minutes).
                        </span>
                    </label>
                    <label className="block text-sm font-medium">
                        Rayons d&apos;élargissement (km)
                        <input placeholder="10, 20" value={draft.steps} onChange={set("steps")} className={field} />
                        <span className="mt-1 block text-xs font-normal text-muted">
                            Séparés par des virgules, croissants, plus grands que le rayon initial, 100 km au plus, quatre valeurs au plus. Vide : pas
                            d&apos;élargissement.
                        </span>
                    </label>
                    {"error" in parsed && (
                        <p role="alert" className="rounded-2xl bg-red-50 px-4 py-3 text-sm text-red-800">
                            {parsed.error}
                        </p>
                    )}
                    <Button type="submit" loading={save.isPending} disabled={"error" in parsed}>
                        Enregistrer
                    </Button>
                </form>
            </Card>

            <Card className="h-fit">
                <h2 className="font-display font-semibold">Ce que cela donne</h2>
                {"value" in parsed ? (
                    <ol className="mt-3 space-y-3 text-sm">
                        <li>
                            <span className="font-semibold">Cercle 1</span>, à la publication : les {parsed.value.first_circle_size} goomboistes
                            disponibles les plus proches, dans {parsed.value.initial_radius_km} km.
                        </li>
                        <li>
                            <span className="font-semibold">Cercle 2</span>, {formatDelay(parsed.value.circle_delay_seconds)} plus tard : tous les autres
                            dans {parsed.value.initial_radius_km} km.
                        </li>
                        {parsed.value.radius_steps_km.map((km, i) => (
                            <li key={km}>
                                <span className="font-semibold">Cercle {i + 3}</span>, {formatDelay(parsed.value.circle_delay_seconds)} plus tard : tous
                                ceux dans {km} km.
                            </li>
                        ))}
                        <li className="text-muted">
                            Ensuite le bara reste ouvert, sans nouvelle notification. La diffusion s&apos;arrête dès que toutes les places sont prises.
                        </li>
                    </ol>
                ) : (
                    <p className="mt-3 text-sm text-muted">Corrigez les réglages pour voir le déroulé.</p>
                )}
            </Card>
        </div>
    );
}

function formatDelay(seconds: number): string {
    if (seconds < 60) return `${seconds} s`;
    const minutes = Math.floor(seconds / 60);
    const rest = seconds % 60;
    if (minutes < 60) return rest ? `${minutes} min ${rest} s` : `${minutes} min`;
    const hours = Math.floor(minutes / 60);
    const min = minutes % 60;
    return min ? `${hours} h ${min} min` : `${hours} h`;
}
