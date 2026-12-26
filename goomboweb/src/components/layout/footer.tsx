import Link from "next/link";
import { BRAND } from "@/lib/brand";

export function Footer() {
    return (
        <footer className="border-t">
            <div className="mx-auto flex max-w-6xl flex-col gap-3 px-4 py-6 text-sm text-muted sm:flex-row sm:items-center sm:justify-between">
                <p>
                    © {new Date().getFullYear()} {BRAND.name} · {BRAND.tagline}
                </p>
                <nav className="flex flex-wrap gap-x-5 gap-y-2">
                    <Link href="/confidentialite" className="hover:text-ink">
                        Confidentialité
                    </Link>
                    <Link href="/admin" className="hover:text-ink">
                        Espace équipe
                    </Link>
                </nav>
            </div>
        </footer>
    );
}
