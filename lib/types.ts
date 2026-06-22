export type Role = 'admin' | 'member'
export type AccountType = 'bank' | 'credit_card' | 'cash' | 'savings' | 'investment'
export type AccountOwnership = 'shared' | 'personal'
export type TransactionType = 'income' | 'expense' | 'transfer'

export interface Household {
  id: string
  name: string
  created_by: string
  created_at: string
}

export interface HouseholdMember {
  id: string
  household_id: string
  user_id: string
  role: Role
  joined_at: string
}

export interface Invite {
  id: string
  household_id: string
  email: string
  token: string
  invited_by: string
  accepted_at: string | null
  expires_at: string
  created_at: string
}

export interface Account {
  id: string
  household_id: string
  created_by: string
  name: string
  type: AccountType
  starting_balance: number
  currency: string
  color: string | null
  ownership: AccountOwnership
  created_at: string
}

export interface Category {
  id: string
  household_id: string
  name: string
  color: string | null
  icon: string | null
  is_default: boolean
  created_at: string
}

export interface Transaction {
  id: string
  household_id: string
  account_id: string
  category_id: string | null
  logged_by: string
  amount: number
  type: TransactionType
  date: string
  merchant: string | null
  note: string | null
  is_recurring: boolean
  deleted_at: string | null
  created_at: string
}

// Extended types with joined data
export interface TransactionWithRelations extends Transaction {
  account: Pick<Account, 'id' | 'name' | 'color'>
  category: Pick<Category, 'id' | 'name' | 'color' | 'icon'> | null
}
