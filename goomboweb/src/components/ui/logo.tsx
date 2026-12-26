import { Handshake } from "lucide-react";
import Link from "next/link";
import { BRAND } from "@/lib/brand";
import { cn } from "@/lib/utils/cn";

/** Brand mark + name: a handshake, the bara agreed between two people. */
export function Logo({ className, href = "/" }: { className?: string; href?: string }) {
    return (
        <Link href={href} className={cn("inline-flex items-center gap-2.5", className)}>
            <span className="flex size-9 items-center justify-center rounded-xl bg-brand text-on-brand">
                <Handshake className="size-5" />
            </span>
            <span className="font-display text-lg font-bold tracking-tight">{BRAND.name}</span>
        </Link>
    );
}
