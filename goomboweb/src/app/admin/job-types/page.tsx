"use client";

import { keepPreviousData, useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Pencil, Plus, Search } from "lucide-react";
import { useState } from "react";
import { toast } from "sonner";
import { ListState, Pagination } from "@/components/admin/blocks";
import { Drawer, field, PageHeader, Toggle } from "@/components/admin/ui";
import { Button } from "@/components/ui/button";
import { apiErrorMessage } from "@/lib/api/client";
import { useDebounce } from "@/lib/hooks/use-debounce";
import { cn } from "@/lib/utils/cn";
import { backofficeApi } from "@/services/backoffice";
import type { AdminCategory, AdminJobType } from "@/types/goombo";

export default function AdminJobTypesPage() {
    const queryClient = useQueryClient();
    const [search, setSearch] = useState("");
    const [categoryId, setCategoryId] = useState<number | undefined>();
    const [page, setPage] = useState(1);
    const [editing, setEditing] = useState<AdminJobType | "new" | null>(null);
    const q = useDebounce(search.trim(), 350);

    const { data: categories } = useQuery({ queryKey: ["admin-categories"], queryFn: backofficeApi.categories });
    const { data, isLoading, error, refetch } = useQuery({
        queryKey: ["admin-job-types", { q, categoryId, page }],
        queryFn: () => backofficeApi.jobTypes({ q, category_id: categoryId, page, size: 50 }),
        placeholderData: keepPreviousData,
    });

    const refresh = () => {
        queryClient.invalidateQueries({ queryKey: ["admin-job-types"] });
        queryClient.invalidateQueries({ queryKey: ["job-types"] });
    };
    const toggle = useMutation({
        mutationFn: ({ id, is_active }: { id: number; is_active: boolean }) => backofficeApi.updateJobType(id, { is_active }),
        onSuccess: refresh,
        onError: (e) => toast.error(apiErrorMessage(e)),
    });

    return (
        <div>
            <PageHeader
                title="Types de bara"
                hint="Le catalogue des petits bara proposés à la publication : le goombosend en choisit un ou écrit le sien. Un type désactivé n'est plus proposé ; rien ne se supprime."
            >
                <Button onClick={() => setEditing("new")} disabled={!categories?.length}>
                    <Plus /> Ajouter
                </Button>
            </PageHeader>

            <div className="mt-6 grid gap-3 sm:grid-cols-[1fr_auto]">
                <label className="relative block">
                    <span className="sr-only">Rechercher un type de bara</span>
                    <Search className="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted" />
                    <input
                        type="search"
                        placeholder="Nom du bara"
                        value={search}
                        maxLength={80}
                        onChange={(e) => {
                            setSearch(e.target.value);
                            setPage(1);
                        }}
                        className={cn(field, "mt-0 pl-9")}
                    />
                </label>
                <select
                    aria-label="Catégorie"
                    value={categoryId ?? ""}
                    onChange={(e) => {
                        setCategoryId(e.target.value ? Number(e.target.value) : undefined);
                        setPage(1);
                    }}
                    className={cn(field, "mt-0 sm:w-72")}
                >
                    <option value="">Toutes les catégories</option>
                    {categories?.map((c) => (
                        <option key={c.id} value={c.id}>
                            {c.name}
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
                    emptyTitle="Aucun type de bara ne correspond"
                    emptyHint="Changez la recherche ou ajoutez-le au catalogue."
                />
                {data && data.items.length > 0 && (
                    <>
                        <ul className="space-y-2">
                            {data.items.map((t) => (
                                <li key={t.id} className={cn("flex flex-wrap items-center gap-3 rounded-2xl bg-surface px-4 py-3 shadow-soft", !t.is_active && "opacity-60")}>
                                    <div className="min-w-0 flex-1">
                                        <p className="font-medium">{t.name}</p>
                                        <p className="truncate text-sm text-muted">
                                            {t.category.name} · {t.jobs_count} bara publié{t.jobs_count > 1 ? "s" : ""}
                                        </p>
                                    </div>
                                    <label className="flex items-center gap-2 text-sm">
                                        <Toggle checked={t.is_active} label={`${t.name} : actif`} onChange={(is_active) => toggle.mutate({ id: t.id, is_active })} />
                                        Actif
                                    </label>
                                    <Button size="sm" variant="outline" onClick={() => setEditing(t)}>
                                        <Pencil /> Modifier
                                    </Button>
                                </li>
                            ))}
                        </ul>
                        <Pagination page={data.page} totalPages={data.total_pages} total={data.total} onPage={setPage} />
                    </>
                )}
            </div>

            {editing && categories && (
                <JobTypeForm
                    jobType={editing === "new" ? null : editing}
                    categories={categories}
                    defaultCategoryId={categoryId}
                    onClose={() => setEditing(null)}
                    onSaved={() => {
                        refresh();
                        queryClient.invalidateQueries({ queryKey: ["admin-categories"] });
                        setEditing(null);
                    }}
                />
            )}
        </div>
    );
}

function JobTypeForm({
    jobType,
    categories,
    defaultCategoryId,
    onClose,
    onSaved,
}: {
    jobType: AdminJobType | null;
    categories: AdminCategory[];
    defaultCategoryId: number | undefined;
    onClose: () => void;
    onSaved: () => void;
}) {
    const [name, setName] = useState(jobType?.name ?? "");
    const [categoryId, setCategoryId] = useState<number>(jobType?.category.id ?? defaultCategoryId ?? categories[0].id);
    const save = useMutation({
        mutationFn: () => {
            const input = { name: name.trim(), category_id: categoryId };
            return jobType ? backofficeApi.updateJobType(jobType.id, input) : backofficeApi.createJobType(input);
        },
        onSuccess: () => {
            toast.success(jobType ? "Type de bara mis à jour" : "Type de bara ajouté");
            onSaved();
        },
        onError: (e) => toast.error(apiErrorMessage(e)),
    });

    return (
        <Drawer title={jobType ? "Modifier le type de bara" : "Nouveau type de bara"} onClose={onClose}>
            <form
                className="mt-6 space-y-4"
                onSubmit={(e) => {
                    e.preventDefault();
                    save.mutate();
                }}
            >
                <label className="block text-sm font-medium">
                    Nom
                    <input
                        autoFocus
                        required
                        minLength={3}
                        maxLength={80}
                        placeholder="Décharger un camion"
                        value={name}
                        onChange={(e) => setName(e.target.value)}
                        className={field}
                    />
                </label>
                <label className="block text-sm font-medium">
                    Catégorie
                    <select value={categoryId} onChange={(e) => setCategoryId(Number(e.target.value))} className={field}>
                        {categories.map((c) => (
                            <option key={c.id} value={c.id}>
                                {c.name}
                                {c.is_active ? "" : " (désactivée)"}
                            </option>
                        ))}
                    </select>
                </label>
                <Button type="submit" loading={save.isPending} disabled={name.trim().length < 3}>
                    Enregistrer
                </Button>
            </form>
        </Drawer>
    );
}
