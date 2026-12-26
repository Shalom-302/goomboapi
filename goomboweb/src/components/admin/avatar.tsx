import { mediaUrl } from "@/lib/api/client";
import { cn } from "@/lib/utils/cn";

/** A member's photo, or their initial on a quiet fill. */
export function Avatar({ name, photoUrl, className }: { name: string; photoUrl: string | null | undefined; className?: string }) {
    return (
        <span className={cn("flex size-12 shrink-0 items-center justify-center overflow-hidden rounded-full bg-soft font-display font-semibold text-brand-dark", className)}>
            {photoUrl ? <img src={mediaUrl(photoUrl)} alt="" loading="lazy" className="size-full object-cover" /> : name.trim().charAt(0).toUpperCase() || "?"}
        </span>
    );
}
