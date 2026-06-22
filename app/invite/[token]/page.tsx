import { createClient } from '@/lib/supabase/server'
import { redirect } from 'next/navigation'
import AcceptInviteClient from './accept-invite-client'

export default async function InvitePage({ params }: { params: { token: string } }) {
  const supabase = createClient()

  const { data: invite } = await supabase
    .from('invites')
    .select('id, email, household_id, accepted_at, expires_at, household:households(name)')
    .eq('token', params.token)
    .single()

  if (!invite || invite.accepted_at || new Date(invite.expires_at) < new Date()) {
    redirect('/login?error=invite_invalid')
  }

  return (
    <AcceptInviteClient
      token={params.token}
      email={invite.email}
      householdName={(invite.household as unknown as { name: string } | null)?.name ?? ''}
    />
  )
}
