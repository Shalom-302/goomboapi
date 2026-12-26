"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { ArrowDown, ArrowUp, Pencil, Plus } from "lucide-react";
import { useState } from "react";
import { toast } from "sonner";
import { ListState } from "@/components/admin/blocks";
import { Drawer, field, PageHeader, Toggle } from "@/components/admin/ui";
import { Button } from "@/components/ui/button";
import { apiErrorMessage } from "@/lib/api/client";
import { cn } from "@/lib/utils/cn";
import type { ReferentialInput } from "@/types/goombo";

// Categories and skills are managed the same way: create, rename, order,
// activate / deactivate. Nothing is ever deleted.

type Item = { id: number; name: string; is_active: boolean; sort_order: number };

type Props<T extends Item> = {
    queryKey: string;
    title: string;
    hint: string;
    /** "catégorie" / "compétence", used in buttons and toasts. */
    noun: string;
    list: () => Promise<T[]>;
    create: (input: { name: string; sort_order?: number }) => Promise<T>;
    update: (id: number, input: ReferentialInput) => Promise<T>;
    /** Secondary line of a row: usage count, slug... */
    detail: (item: T) => string;
    /** Public query keys to refresh after a change. */
    alsoInvalidate?: string[];
};

export function ReferentialPage<T extends Item>({ queryKey, title, hint, noun, list, create, update, detail, alsoInvalidate = [] }: Props<T>) {
    const queryClient = useQueryClient();
    const [editing, setEditing] = useState<T | "new" | null>(null);
    const [moving, setMoving] = useState(false);
    const { data: items, isLoading, error, refetch } = useQuery({ queryKey: [queryKey], queryFn: list });

    const refresh = () => [queryKey, ...alsoInvalidate].forEach((key) => queryClient.invalidateQueries({ queryKey: [key] }));

    const toggle = useMutation({
        mutationFn: ({ id, is_active }: { id: number; is_active: boolean }) => update(id, { is_active }),
        onSuccess: refresh,
        onError: (e) => toast.error(apiErrorMessage(e)),
    });

    // Swap with the neighbour, then renumber so the order stays clean.
    const move = async (index: number, delta: -1 | 1) => {
        if (!items || moving) return;
        const next = [...items];
        const target = index + delta;
        if (target < 0 || target >= next.length) return;
        [next[index], next[target]] = [next[target], next[index]];
        setMoving(true);
        try {
            await Promise.all(next.map((item, i) => (item.sort_order === i ? null : update(item.id, { sort_order: i }))));
        } catch (e) {
            toast.error(apiErrorMessage(e));
        } finally {
            setMoving(false);
            refresh();
        }
    };

    return (
        <div>
            <PageHeader title={title} hint={hint}>
                <Button onClick={() => setEditing("new")}>
                    <Plus /> Ajouter
                </Button>
            </PageHeader>

            <div className="mt-6">
                <ListState
                    isLoading={isLoading}
                    error={error}
                    isEmpty={items?.length === 0}
                    onRetry={refetch}
                    emptyTitle={`Aucune ${noun} pour le moment`}
                    emptyHint="Ajoutez la première avec le bouton ci-dessus."
                />
                <ul className="space-y-3">
                    {items?.map((item, i) => (
                        <li key={item.id} className={cn("flex flex-wrap items-center gap-3 rounded-3xl bg-surface p-4 shadow-soft", !item.is_active && "opacity-60")}>
                            <div className="flex flex-col">
                                <button
                                    type="button"
                                    disabled={i === 0 || moving}
                                    onClick={() => move(i, -1)}
                                    aria-label={`Monter ${item.name}`}
                                    className="cursor-pointer rounded-full p-1.5 hover:bg-soft disabled:cursor-default disabled:opacity-20"
                                >
                                    <ArrowUp className="size-4" />
                                </button>
                                <button
                                    type="button"
                                    disabled={i === items.length - 1 || moving}
                                    onClick={() => move(i, 1)}
                                    aria-label={`Descendre ${item.name}`}
                                    className="cursor-pointer rounded-full p-1.5 hover:bg-soft disabled:cursor-default disabled:opacity-20"
                                >
                                    <ArrowDown className="size-4" />
                                </button>
                            </div>
                            <div className="min-w-0 flex-1">
                                <p className="font-display font-semibold">{item.name}</p>
                                <p className="truncate text-sm text-muted">{detail(item)}</p>
                            </div>
                            <label className="flex items-center gap-2 text-sm">
                                <Toggle checked={item.is_active} label={`${item.name} : active`} onChange={(is_active) => toggle.mutate({ id: item.id, is_active })} />
                                Active
                            </label>
                            <Button size="sm" variant="outline" onClick={() => setEditing(item)}>
                                <Pencil /> Renommer
                            </Button>
                        </li>
                    ))}
                </ul>
            </div>

            {editing && (
                <NameForm
                    noun={noun}
                    item={editing === "new" ? null : editing}
                    save={(name) => (editing === "new" ? create({ name, sort_order: items?.length ?? 0 }) : update(editing.id, { name }))}
                    onClose={() => setEditing(null)}
                    onSaved={() => {
                        refresh();
                        setEditing(null);
                    }}
                />
            )}
        </div>
    );
}

function NameForm({ noun, item, save, onClose, onSaved }: { noun: string; item: Item | null; save: (name: string) => Promise<unknown>; onClose: () => void; onSaved: () => void }) {
    const [name, setName] = useState(item?.name ?? "");
    const mutation = useMutation({
        mutationFn: () => save(name.trim()),
        onSuccess: () => {
            toast.success(item ? "Nom mis à jour" : "Ajout enregistré");
            onSaved();
        },
        onError: (e) => toast.error(apiErrorMessage(e)),
    });

    return (
        <Drawer title={item ? `Renommer la ${noun}` : `Nouvelle ${noun}`} onClose={onClose}>
            <form
                className="mt-6 space-y-4"
                onSubmit={(e) => {
                    e.preventDefault();
                    mutation.mutate();
                }}
            >
                <label className="block text-sm font-medium">
                    Nom
                    <input autoFocus required minLength={2} maxLength={60} value={name} onChange={(e) => setName(e.target.value)} className={field} />
                </label>
                <Button type="submit" loading={mutation.isPending} disabled={name.trim().length < 2}>
                    Enregistrer
                </Button>
            </form>
        </Drawer>
    );
}
