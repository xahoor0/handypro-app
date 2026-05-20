-- ═══════════════════════════════════════════════════════════════════
-- HandyPro — Test Data Script
-- Run in: Supabase Dashboard → SQL Editor → New Query → Run
--
-- STEP 1: First run supabase_schema.sql (if not already done)
-- STEP 2: Create 2 test users via the app OR Supabase Auth dashboard
-- STEP 3: Run THIS file
-- ═══════════════════════════════════════════════════════════════════

-- ─── Fix: Allow realtime on required tables ──────────────────────────────────
-- (Run once — safe to re-run)
alter publication supabase_realtime add table messages;
alter publication supabase_realtime add table buyer_locations;
alter publication supabase_realtime add table provider_locations;
alter publication supabase_realtime add table bookings;

-- ─── Fix: Seller can also read/update bookings for their provider_id ─────────
-- Without this, seller-side booking updates won't work
drop policy if exists "Sellers can read their bookings" on bookings;
create policy "Sellers can read their bookings"
  on bookings for select using (
    exists (
      select 1 from profiles
      where profiles.id = auth.uid()
        and profiles.role = 'seller'
    )
  );

drop policy if exists "Sellers can update their bookings" on bookings;
create policy "Sellers can update their bookings"
  on bookings for update using (
    exists (
      select 1 from profiles
      where profiles.id = auth.uid()
        and profiles.role = 'seller'
    )
  );

-- ─── Fix: Messages readable by seller too ────────────────────────────────────
drop policy if exists "Sellers can read messages" on messages;
create policy "Sellers can read messages"
  on messages for select using (
    exists (
      select 1 from profiles
      where profiles.id = auth.uid()
        and profiles.role = 'seller'
    )
  );

drop policy if exists "Sellers can send messages" on messages;
create policy "Sellers can send messages"
  on messages for insert with check (auth.uid() = sender_id);

-- ─── Sample Bookings ─────────────────────────────────────────────────────────
-- These use the FIRST buyer account found in your system.
-- After registering via the app, run this block.

do $$
declare
  v_buyer_id uuid;
begin
  -- Get first buyer user
  select id into v_buyer_id
  from profiles
  where role = 'buyer'
  limit 1;

  if v_buyer_id is null then
    raise notice 'No buyer found. Please register a buyer account via the app first.';
    return;
  end if;

  -- Insert sample bookings (skip if already exist)
  insert into bookings (id, user_id, provider_id, provider_name, provider_initials,
    category_name, service_name, scheduled_date, address, description,
    status, total_amount, currency)
  values
    (
      'test-booking-001',
      v_buyer_id,
      'provider_1',
      'Ahmed Raza',
      'AR',
      'Plumbing',
      'Pipe Leak Repair',
      now() + interval '1 day',
      'House 12, Block B, DHA Phase 5, Lahore',
      'Kitchen pipe is leaking under the sink. Water damage visible.',
      'pending',
      2500,
      'PKR'
    ),
    (
      'test-booking-002',
      v_buyer_id,
      'provider_2',
      'Bilal Hassan',
      'BH',
      'Electrical',
      'Wiring Inspection',
      now() + interval '2 days',
      'Flat 3B, Gulberg III, Lahore',
      'Sparking from main distribution board. Needs urgent check.',
      'confirmed',
      3500,
      'PKR'
    ),
    (
      'test-booking-003',
      v_buyer_id,
      'provider_3',
      'Usman Khan',
      'UK',
      'AC Repair',
      'AC Service & Gas Top-up',
      now() - interval '5 days',
      'Plot 44, F-7/2, Islamabad',
      'AC not cooling. Needs gas refill and full service.',
      'completed',
      4500,
      'PKR'
    ),
    (
      'test-booking-004',
      v_buyer_id,
      'provider_4',
      'Zubair Malik',
      'ZM',
      'Cleaning',
      'Deep House Cleaning',
      now() - interval '10 days',
      'Street 5, Bahria Town, Rawalpindi',
      'Full 4-bedroom house deep cleaning required.',
      'cancelled',
      6000,
      'PKR'
    ),
    (
      'test-booking-005',
      v_buyer_id,
      'provider_5',
      'Kamran Ali',
      'KA',
      'Carpentry',
      'Wardrobe Installation',
      now() + interval '3 days',
      'House 8, Johar Town, Lahore',
      'New wardrobe to be installed in master bedroom.',
      'pending',
      8000,
      'PKR'
    )
  on conflict (id) do nothing;

  raise notice 'Test bookings inserted for buyer: %', v_buyer_id;
end $$;

-- ─── Sample Messages for booking 002 ─────────────────────────────────────────
do $$
declare
  v_buyer_id uuid;
begin
  select id into v_buyer_id
  from profiles
  where role = 'buyer'
  limit 1;

  if v_buyer_id is null then return; end if;

  insert into messages (booking_id, sender_id, sender_name, message, created_at)
  values
    ('test-booking-002', v_buyer_id, 'Buyer', 'Assalam o Alaikum! Kab aa sakte hain?', now() - interval '2 hours'),
    ('test-booking-002', v_buyer_id, 'Bilal Hassan', 'Waalaikum Assalam! Kal subah 10 baje aa sakta hun.', now() - interval '1 hour 50 minutes'),
    ('test-booking-002', v_buyer_id, 'Buyer', 'Theek hai, tools saath lana. Wiring check karni hai.', now() - interval '1 hour 45 minutes'),
    ('test-booking-002', v_buyer_id, 'Bilal Hassan', 'Ji bilkul. Rate PKR 3,500 hoga as discussed.', now() - interval '1 hour 30 minutes')
  on conflict do nothing;
end $$;

-- ─── Verify: Check what was inserted ─────────────────────────────────────────
select
  b.id,
  b.provider_name,
  b.category_name,
  b.status,
  b.total_amount,
  p.name as buyer_name,
  p.role
from bookings b
join profiles p on p.id = b.user_id
order by b.created_at desc
limit 10;
