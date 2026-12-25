-- For a server that still has the tables of the old app: nobody but the
-- administrator can reach them any more. Nothing is deleted. Runs as the owner
-- of the tables, after the migrations. The way back is open_old_tables.sql.
begin;
revoke all on
  public.activity_log, public.expense_comments, public.expense_payers,
  public.expense_splits, public.expenses, public.groups, public.members,
  public.settlements
from anon, authenticated;
revoke all on function public.upsert_expense, public.member_has_expenses
from public, anon, authenticated;
alter publication supabase_realtime drop table
  public.activity_log, public.expense_comments, public.expense_payers,
  public.expense_splits, public.expenses, public.groups, public.members,
  public.settlements;
commit;
