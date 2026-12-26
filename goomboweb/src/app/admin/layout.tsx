"use client";

import { BriefcaseBusiness, Flag, Globe, LayoutDashboard, ListChecks, LogOut, type LucideIcon, Radio, Tags, Users, Wrench } from "lucide-react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import { Logo } from "@/components/ui/logo";
import { useRequireAuth } from "@/hooks/use-require-auth";
import { cn } from "@/lib/utils/cn";
import { authApi } from "@/services/auth";
import { isAdmin, useAuthStore } from "@/store/auth";

// One entry per back-office page (src/app/admin/<segment>/page.tsx).
const NAV: { href: string; label: string; icon: LucideIcon }[] = [
    { href: "/admin", label: "Tableau de bord", icon: LayoutDashboard },
    { href: "/admin/users", label: "Membres", icon: Users },
    { href: "/admin/reports", label: "Signalements", icon: Flag },
    { href: "/admin/jobs", label: "Bara", icon: BriefcaseBusiness },
    { href: "/admin/job-types", label: "Types de bara", icon: ListChecks },
    { href: "/admin/categories", label: "Catégories", icon: Tags },
    { href: "/admin/skills", label: "Compétences", icon: Wrench },
    { href: "/admin/diffusion", label: "Diffusion", icon: Radio },
];

export default function AdminLayout({ children }: { children: React.ReactNode }) {
    // Signed-in gate only: a member who is not an admin gets a clear message
    // below instead of a silent redirect. The API enforces the role anyway.
    const { ready, user } = useRequireAuth();
    const pathname = usePathname();
    const router = useRouter();
    const clear = useAuthStore((s) => s.clear);

    const logout = async () => {
        try {
            await authApi.logout();
        } catch {
            // The session is dropped locally whatever the API answers.
        }
        // Leave first: clearing the session while still here would send the gate to /auth.
        router.replace("/");
        clear();
    };

    if (!ready) return <div className="min-h-dvh bg-paper" />;

    if (!isAdmin(user)) {
        return (
            <div className="flex min-h-dvh flex-col items-center justify-center bg-paper px-6 text-center">
                <Logo />
                <h1 className="mt-8 text-2xl font-bold">Cet espace est réservé à l&apos;équipe GOOMBO.</h1>
                <p className="mt-3 max-w-md text-muted">
                    Votre compte est un compte membre : publier ou accepter un bara se fait dans l&apos;application mobile.
                </p>
                <div className="mt-8 flex flex-wrap justify-center gap-3">
                    <Button asChild>
                        <Link href="/">Retour à l&apos;accueil</Link>
                    </Button>
                    <Button variant="outline" onClick={logout}>
                        <LogOut /> Se déconnecter
                    </Button>
                </div>
            </div>
        );
    }

    return (
        <div className="min-h-dvh bg-paper md:flex">
            <aside className="border-b bg-surface md:sticky md:top-0 md:h-dvh md:w-60 md:shrink-0 md:border-r md:border-b-0">
                <div className="flex items-center justify-between px-4 py-4 md:block md:px-5 md:py-6">
                    <Logo href="/admin" />
                    <Link href="/" className="inline-flex items-center gap-1.5 text-xs font-medium text-muted hover:text-ink md:mt-3">
                        <Globe className="size-3.5" /> Voir le site
                    </Link>
                </div>
                <nav className="flex gap-1 overflow-x-auto px-3 pb-3 scrollbar-hide md:flex-col">
                    {NAV.map((n) => {
                        const active = n.href === "/admin" ? pathname === "/admin" : (pathname === n.href || pathname.startsWith(`${n.href}/`));
                        return (
                            <Link
                                key={n.href}
                                href={n.href}
                                className={cn(
                                    "flex shrink-0 items-center gap-2.5 rounded-xl px-3 py-2.5 text-sm font-medium transition",
                                    active ? "bg-brand text-on-brand" : "text-ink/70 hover:bg-soft hover:text-ink",
                                )}
                            >
                                <n.icon className="size-4" /> {n.label}
                            </Link>
                        );
                    })}
                    <button
                        type="button"
                        onClick={logout}
                        className="flex shrink-0 cursor-pointer items-center gap-2.5 rounded-xl px-3 py-2.5 text-sm font-medium text-ink/70 transition hover:bg-soft hover:text-ink md:mt-4 md:border-t md:border-line md:pt-4 md:rounded-t-none"
                    >
                        <LogOut className="size-4" /> Déconnexion
                    </button>
                </nav>
            </aside>
            <main className="min-w-0 flex-1 px-4 py-6 md:px-8 md:py-8">{children}</main>
        </div>
    );
}
