"use client";

import { keepPreviousData, useQuery } from "@tanstack/react-query";
import { Search, Star } from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { Chips, ListState, Pagination } from "@/components/admin/blocks";
import { Badge, field, PageHeader } from "@/components/admin/ui";
import { Avatar } from "@/components/admin/avatar";
import { formatPhone, formatPlace, formatRating } from "@/lib/format";
import { useDebounce } from "@/lib/hooks/use-debounce";
import { cn } from "@/lib/utils/cn";
import { backofficeApi } from "@/services/backoffice";

type Filter = "goomboiste" | "goombosend" | "suspended";

const FILTERS: { value: Filter | undefined; label: string }[] = [
    { value: undefined, label: "Tous" },
    { value: "goomboiste", label: "Goomboistes" },
    { value: "goombosend", label: "Goombosends" },
    { value: "suspended", label: "Suspendus" },
];

export default function AdminUsersPage() {
    const [search, setSearch] = useState("");
    const [filter, setFilter] = useState<Filter | undefined>();
    const [page, setPage] = useState(1);
    const q = useDebounce(search.trim(), 350);

    const { data, isLoading, error, refetch } = useQuery({
        queryKey: ["admin-users", { q, filter, page }],
        queryFn: () =>
            backofficeApi.users({
                q,
                page,
                suspended: filter === "suspended" ? true : undefined,
                role: filter === "goomboiste" || filter === "goombosend" ? filter : undefined,
            }),
        placeholderData: keepPreviousData,
    });

    return (
        <div>
            <PageHeader
                title="Membres"
                hint="Un même compte peut être goomboiste (il a pris un bara) et goombosend (il en a publié un). La position d'un membre n'est jamais visible ici."
            />

            <div className="mt-6 space-y-3">
                <label className="relative block">
                    <span className="sr-only">Rechercher un membre</span>
                    <Search className="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted" />
                    <input
                        type="search"
                        placeholder="Nom ou numéro de téléphone"
                        value={search}
                        maxLength={100}
                        onChange={(e) => {
                            setSearch(e.target.value);
                            setPage(1);
                        }}
                        className={cn(field, "mt-0 pl-9")}
                    />
                </label>
                <Chips
                    label="Filtrer les membres"
                    options={FILTERS}
                    value={filter}
                    onChange={(value) => {
                        setFilter(value);
                        setPage(1);
                    }}
                />
            </div>

            <div className="mt-4">
                <ListState
                    isLoading={isLoading}
                    error={error}
                    isEmpty={data?.items.length === 0}
                    onRetry={refetch}
                    emptyTitle="Aucun membre ne correspond"
                    emptyHint="Changez le filtre ou la recherche."
                />
                {data && data.items.length > 0 && (
                    <>
                        <ul className="space-y-3">
                            {data.items.map((u) => (
                                <li key={u.id}>
                                    <Link href={`/admin/users/${u.id}`} className="flex items-start gap-3 rounded-3xl bg-surface p-4 shadow-soft transition hover:shadow-lift">
                                        <Avatar name={u.full_name} photoUrl={u.photo_url} />
                                        <div className="min-w-0 flex-1">
                                            <div className="flex flex-wrap items-center gap-2">
                                                <p className="font-display font-semibold">{u.full_name}</p>
                                                {!u.is_active && <Badge tone="bg-red-50 text-red-700">Suspendu</Badge>}
                                                {u.is_available && <Badge tone="bg-emerald-50 text-emerald-800">Disponible</Badge>}
                                                {u.reports_against > 0 && (
                                                    <Badge tone="bg-amber-50 text-amber-800">
                                                        {u.reports_against} signalement{u.reports_against > 1 ? "s" : ""}
                                                    </Badge>
                                                )}
                                            </div>
                                            <p className="mt-0.5 text-sm text-muted">
                                                {[formatPhone(u.phone), formatPlace(u.commune, u.quartier)].filter(Boolean).join(" · ")}
                                            </p>
                                            <div className="mt-2 flex flex-wrap gap-x-4 gap-y-1 text-sm">
                                                <span className="inline-flex items-center gap-1 font-semibold">
                                                    <Star className="size-3.5 text-amber-500" />
                                                    {formatRating(u.rating_avg)}
                                                    {u.rating_count > 0 && <span className="font-normal text-muted">({u.rating_count} avis)</span>}
                                                </span>
                                                <span>
                                                    {u.jobs_done} bara réalisé{u.jobs_done > 1 ? "s" : ""}
                                                </span>
                                                <span className="text-muted">
                                                    {u.jobs_published} publié{u.jobs_published > 1 ? "s" : ""} · {u.jobs_accepted} accepté{u.jobs_accepted > 1 ? "s" : ""}
                                                </span>
                                            </div>
                                        </div>
                                    </Link>
                                </li>
                            ))}
                        </ul>
                        <Pagination page={data.page} totalPages={data.total_pages} total={data.total} onPage={setPage} />
                    </>
                )}
            </div>
        </div>
    );
}
