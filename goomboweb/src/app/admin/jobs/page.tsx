"use client";

import { keepPreviousData, useQuery } from "@tanstack/react-query";
import { Search } from "lucide-react";
import { useState } from "react";
import { JobCard, ListState, Pagination } from "@/components/admin/blocks";
import { field, PageHeader } from "@/components/admin/ui";
import { JOB_STATUS_FILTERS, JOB_STATUS_LABEL } from "@/lib/format";
import { useDebounce } from "@/lib/hooks/use-debounce";
import { cn } from "@/lib/utils/cn";
import { backofficeApi } from "@/services/backoffice";
import type { JobStatus } from "@/types/goombo";

type Visibility = "" | "hidden" | "visible";

export default function AdminJobsPage() {
    const [search, setSearch] = useState("");
    const [status, setStatus] = useState<JobStatus | "">("");
    const [visibility, setVisibility] = useState<Visibility>("");
    const [page, setPage] = useState(1);
    const q = useDebounce(search.trim(), 350);

    const hidden = visibility === "" ? undefined : visibility === "hidden";
    const { data, isLoading, error, refetch } = useQuery({
        queryKey: ["admin-jobs", { q, status, hidden, page }],
        queryFn: () => backofficeApi.jobs({ q, status: status || undefined, hidden, page }),
        placeholderData: keepPreviousData,
    });

    return (
        <div>
            <PageHeader title="Bara" hint="Tous les bara publiés. L'adresse et la position exactes ne sont jamais visibles ici." />

            <div className="mt-6 grid gap-3 sm:grid-cols-[1fr_auto_auto]">
                <label className="relative block">
                    <span className="sr-only">Rechercher un bara</span>
                    <Search className="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted" />
                    <input
                        type="search"
                        placeholder="Titre ou description"
                        value={search}
                        maxLength={100}
                        onChange={(e) => {
                            setSearch(e.target.value);
                            setPage(1);
                        }}
                        className={cn(field, "mt-0 pl-9")}
                    />
                </label>
                <select
                    aria-label="Statut"
                    value={status}
                    onChange={(e) => {
                        setStatus(e.target.value as JobStatus | "");
                        setPage(1);
                    }}
                    className={cn(field, "mt-0 sm:w-56")}
                >
                    <option value="">Tous les statuts</option>
                    {JOB_STATUS_FILTERS.map((s) => (
                        <option key={s} value={s}>
                            {JOB_STATUS_LABEL[s]}
                        </option>
                    ))}
                </select>
                <select
                    aria-label="Visibilité"
                    value={visibility}
                    onChange={(e) => {
                        setVisibility(e.target.value as Visibility);
                        setPage(1);
                    }}
                    className={cn(field, "mt-0 sm:w-44")}
                >
                    <option value="">Masqués ou non</option>
                    <option value="hidden">Masqués</option>
                    <option value="visible">Non masqués</option>
                </select>
            </div>

            <div className="mt-4">
                <ListState
                    isLoading={isLoading}
                    error={error}
                    isEmpty={data?.items.length === 0}
                    onRetry={refetch}
                    emptyTitle="Aucun bara ne correspond"
                    emptyHint="Changez les filtres ou la recherche."
                />
                {data && data.items.length > 0 && (
                    <>
                        <ul className="space-y-3">
                            {data.items.map((job) => (
                                <li key={job.id}>
                                    <JobCard job={job} />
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
