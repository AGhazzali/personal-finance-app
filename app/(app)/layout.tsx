import { redirect } from 'next/navigation'
import { createClient } from '@/lib/supabase/server'
import Sidebar from '@/components/layout/sidebar'

export default async function AppLayout({ children }: { children: React.ReactNode }) {
  const supabase = createClient()
  const { data: { user } } = await supabase.auth.getUser()

  if (!user) {
    redirect('/login')
  }

  // Fetch household membership
  const { data: membership } = await supabase
    .from('household_members')
    .select('role, household:households(id, name)')
    .eq('user_id', user.id)
    .single()

  // New user — no household yet (edge case: signup DB trigger may not have run)
  if (!membership) {
    redirect('/login')
  }

  return (
    <div className="flex h-screen overflow-hidden">
      <Sidebar
        householdName={(membership.household as unknown as { name: string } | null)?.name ?? ''}
        role={membership.role as 'admin' | 'member'}
      />
      <main className="flex-1 overflow-y-auto p-6">
        {children}
      </main>
    </div>
  )
}
