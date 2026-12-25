-- Takes back close_old_tables.sql.
begin;
grant all on
  public.activity_log, public.expense_comments, public.expense_payers,
  public.expense_splits, public.expenses, public.groups, public.members,
  public.settlements
to anon, authenticated;
grant execute on function public.upsert_expense, public.member_has_expenses
to public, anon, authenticated;
alter publication supabase_realtime add table
  public.activity_log, public.expense_comments, public.expense_payers,
  public.expense_splits, public.expenses, public.groups, public.members,
  public.settlements;
commit;
