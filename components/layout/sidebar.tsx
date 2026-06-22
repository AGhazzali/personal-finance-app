'use client'

import Link from 'next/link'
import { usePathname } from 'next/navigation'
import {
  LayoutDashboard,
  ArrowLeftRight,
  CreditCard,
  BarChart3,
  Tag,
  Settings,
  LogOut,
} from 'lucide-react'
import { cn } from '@/lib/utils'
import { createClient } from '@/lib/supabase/client'
import { useRouter } from 'next/navigation'
import type { Role } from '@/lib/types'

const navItems = [
  { href: '/dashboard',     label: 'Dashboard',    icon: LayoutDashboard },
  { href: '/transactions',  label: 'Transactions', icon: ArrowLeftRight },
  { href: '/accounts',      label: 'Accounts',     icon: CreditCard },
  { href: '/reports',       label: 'Reports',      icon: BarChart3 },
]

const adminItems = [
  { href: '/categories', label: 'Categories', icon: Tag },
]

const settingsItems = [
  { href: '/settings/household', label: 'Household', icon: Settings },
  { href: '/settings/profile',   label: 'Profile',   icon: Settings },
]

interface SidebarProps {
  householdName: string
  role: Role
}

export default function Sidebar({ householdName, role }: SidebarProps) {
  const pathname = usePathname()
  const router = useRouter()

  async function handleSignOut() {
    const supabase = createClient()
    await supabase.auth.signOut()
    router.push('/login')
    router.refresh()
  }

  return (
    <aside className="flex w-56 flex-col border-r bg-background">
      <div className="px-4 py-5 border-b">
        <p className="text-xs font-medium text-muted-foreground uppercase tracking-wide">Household</p>
        <p className="mt-0.5 font-semibold truncate">{householdName}</p>
      </div>

      <nav className="flex-1 overflow-y-auto px-2 py-4 space-y-1">
        {navItems.map(({ href, label, icon: Icon }) => (
          <NavLink key={href} href={href} label={label} icon={<Icon size={16} />} active={pathname === href} />
        ))}

        {role === 'admin' && (
          <>
            <p className="pt-4 pb-1 px-2 text-xs font-medium text-muted-foreground uppercase tracking-wide">Admin</p>
            {adminItems.map(({ href, label, icon: Icon }) => (
              <NavLink key={href} href={href} label={label} icon={<Icon size={16} />} active={pathname === href} />
            ))}
          </>
        )}

        <p className="pt-4 pb-1 px-2 text-xs font-medium text-muted-foreground uppercase tracking-wide">Settings</p>
        {settingsItems.map(({ href, label, icon: Icon }) => (
          <NavLink key={href} href={href} label={label} icon={<Icon size={16} />} active={pathname.startsWith(href)} />
        ))}
      </nav>

      <div className="px-2 py-3 border-t">
        <button
          onClick={handleSignOut}
          className="flex w-full items-center gap-2 rounded-md px-2 py-2 text-sm text-muted-foreground hover:bg-muted hover:text-foreground transition-colors"
        >
          <LogOut size={16} />
          Sign out
        </button>
      </div>
    </aside>
  )
}

function NavLink({ href, label, icon, active }: { href: string; label: string; icon: React.ReactNode; active: boolean }) {
  return (
    <Link
      href={href}
      className={cn(
        'flex items-center gap-2 rounded-md px-2 py-2 text-sm transition-colors',
        active
          ? 'bg-primary/10 text-primary font-medium'
          : 'text-muted-foreground hover:bg-muted hover:text-foreground'
      )}
    >
      {icon}
      {label}
    </Link>
  )
}
