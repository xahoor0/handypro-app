-- HandyPro Supabase Schema
-- Run this in Supabase Dashboard → SQL Editor → New Query → Run

-- ─── Profiles ────────────────────────────────────────────────────────────────
create table if not exists profiles (
  id uuid references auth.users on delete cascade primary key,
  name text not null,
  role text not null default 'buyer',
  phone text default '',
  city text default '',
  country text default '',
  avatar_url text default '',
  created_at timestamptz default now()
);

-- ─── Bookings ────────────────────────────────────────────────────────────────
create table if not exists bookings (
  id text primary key,
  user_id uuid references auth.users on delete cascade not null,
  provider_id text not null,
  provider_name text not null,
  provider_initials text default '??',
  category_name text not null,
  service_name text not null,
  scheduled_date timestamptz not null,
  address text default '',
  description text default '',
  status text not null default 'pending',
  total_amount float not null default 0,
  currency text not null default 'PKR',
  created_at timestamptz default now()
);

-- ─── Messages ────────────────────────────────────────────────────────────────
create table if not exists messages (
  id uuid default gen_random_uuid() primary key,
  booking_id text references bookings(id) on delete cascade not null,
  sender_id uuid references auth.users on delete cascade not null,
  sender_name text not null,
  message text not null,
  created_at timestamptz default now()
);

-- ─── Buyer Locations ─────────────────────────────────────────────────────────
create table if not exists buyer_locations (
  booking_id text references bookings(id) on delete cascade primary key,
  user_id uuid references auth.users on delete cascade not null,
  lat double precision not null,
  lng double precision not null,
  updated_at timestamptz default now()
);

-- ─── Provider Locations ───────────────────────────────────────────────────────
create table if not exists provider_locations (
  booking_id text references bookings(id) on delete cascade primary key,
  provider_id text not null,
  lat double precision not null,
  lng double precision not null,
  updated_at timestamptz default now()
);

-- ─── Enable RLS ───────────────────────────────────────────────────────────────
alter table profiles enable row level security;
alter table bookings enable row level security;
alter table messages enable row level security;
alter table buyer_locations enable row level security;
alter table provider_locations enable row level security;

-- ─── Drop old policies (safe to re-run) ──────────────────────────────────────
drop policy if exists "Users can read own profile" on profiles;
drop policy if exists "Users can insert own profile" on profiles;
drop policy if exists "Users can update own profile" on profiles;
drop policy if exists "Users can read own bookings" on bookings;
drop policy if exists "Users can create bookings" on bookings;
drop policy if exists "Users can update own bookings" on bookings;
drop policy if exists "Sellers can read their bookings" on bookings;
drop policy if exists "Sellers can update their bookings" on bookings;
drop policy if exists "Booking participants can read messages" on messages;
drop policy if exists "Booking participants can send messages" on messages;
drop policy if exists "Sellers can read messages" on messages;
drop policy if exists "Sellers can send messages" on messages;
drop policy if exists "Owner can upsert own location" on buyer_locations;
drop policy if exists "Anyone with booking can read buyer location" on buyer_locations;
drop policy if exists "Anyone can read provider location for own booking" on provider_locations;
drop policy if exists "Anyone can upsert provider location" on provider_locations;

-- ─── Profiles policies ───────────────────────────────────────────────────────
create policy "Users can read own profile"
  on profiles for select using (auth.uid() = id);

create policy "Users can insert own profile"
  on profiles for insert with check (auth.uid() = id);

create policy "Users can update own profile"
  on profiles for update using (auth.uid() = id);

-- ─── Bookings policies (buyer) ────────────────────────────────────────────────
create policy "Users can read own bookings"
  on bookings for select using (auth.uid() = user_id);

create policy "Users can create bookings"
  on bookings for insert with check (auth.uid() = user_id);

create policy "Users can update own bookings"
  on bookings for update using (auth.uid() = user_id);

-- ─── Bookings policies (seller) ───────────────────────────────────────────────
create policy "Sellers can read their bookings"
  on bookings for select using (
    exists (select 1 from profiles where profiles.id = auth.uid() and profiles.role = 'seller')
  );

create policy "Sellers can update their bookings"
  on bookings for update using (
    exists (select 1 from profiles where profiles.id = auth.uid() and profiles.role = 'seller')
  );

-- ─── Messages policies ────────────────────────────────────────────────────────
create policy "Booking participants can read messages"
  on messages for select using (
    exists (select 1 from bookings where id = booking_id and user_id = auth.uid())
  );

create policy "Booking participants can send messages"
  on messages for insert with check (auth.uid() = sender_id);

create policy "Sellers can read messages"
  on messages for select using (
    exists (select 1 from profiles where profiles.id = auth.uid() and profiles.role = 'seller')
  );

create policy "Sellers can send messages"
  on messages for insert with check (
    auth.uid() = sender_id and
    exists (select 1 from profiles where profiles.id = auth.uid() and profiles.role = 'seller')
  );

-- ─── Buyer location policies ──────────────────────────────────────────────────
create policy "Owner can upsert own location"
  on buyer_locations for all using (auth.uid() = user_id);

create policy "Anyone with booking can read buyer location"
  on buyer_locations for select using (
    exists (select 1 from bookings where id = booking_id and user_id = auth.uid())
  );

-- ─── Provider location policies ───────────────────────────────────────────────
create policy "Anyone can read provider location for own booking"
  on provider_locations for select using (
    exists (select 1 from bookings where id = booking_id and user_id = auth.uid())
  );

create policy "Anyone can upsert provider location"
  on provider_locations for all using (true);

-- ─── Auto-create profile on signup ───────────────────────────────────────────
create or replace function handle_new_user()
returns trigger language plpgsql security definer as $$
begin
  insert into profiles (id, name, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'name', split_part(new.email, '@', 1)),
    coalesce(new.raw_user_meta_data->>'role', 'buyer')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure handle_new_user();

-- ─── Enable Realtime ──────────────────────────────────────────────────────────
alter publication supabase_realtime add table messages;
alter publication supabase_realtime add table bookings;
alter publication supabase_realtime add table buyer_locations;
alter publication supabase_realtime add table provider_locations;

-- ─── Service Providers ───────────────────────────────────────────────────────
create table if not exists service_providers (
  id text primary key,
  name text not null,
  initials text not null default '',
  avatar_color text not null default '#3B82F6',
  rating float not null default 0,
  review_count int not null default 0,
  category_id text not null,
  category_name text not null,
  city text not null,
  country text not null default 'Pakistan',
  country_code text not null default 'PK',
  lat double precision not null default 0,
  lng double precision not null default 0,
  hourly_rate float not null default 0,
  currency text not null default 'PKR',
  bio text not null default '',
  is_verified boolean not null default false,
  is_online boolean not null default false,
  jobs_completed int not null default 0,
  response_time text not null default '< 2 hours',
  skills jsonb not null default '[]',
  cancellation_rate float not null default 0.05,
  on_time_score float not null default 90,
  experience_years int not null default 3,
  specialization text not null default 'intermediate',
  created_at timestamptz default now()
);

-- ─── Service Packages ────────────────────────────────────────────────────────
create table if not exists service_packages (
  id text primary key,
  provider_id text references service_providers(id) on delete cascade not null,
  sort_order int not null default 0,
  name text not null,
  description text not null default '',
  price float not null default 0,
  delivery_days int not null default 1,
  features jsonb not null default '[]'
);

-- ─── Provider Reviews ────────────────────────────────────────────────────────
create table if not exists provider_reviews (
  id text primary key,
  provider_id text references service_providers(id) on delete cascade not null,
  buyer_name text not null,
  buyer_initials text not null default '',
  buyer_avatar_color text not null default '#3B82F6',
  rating float not null default 5,
  comment text not null default '',
  date timestamptz not null default now()
);

-- ─── Enable RLS on provider tables ───────────────────────────────────────────
alter table service_providers enable row level security;
alter table service_packages enable row level security;
alter table provider_reviews enable row level security;

-- ─── Drop old provider policies (safe to re-run) ─────────────────────────────
drop policy if exists "Anyone can read providers" on service_providers;
drop policy if exists "Anyone can read packages" on service_packages;
drop policy if exists "Anyone can read reviews" on provider_reviews;
drop policy if exists "Authenticated can manage providers" on service_providers;
drop policy if exists "Authenticated can manage packages" on service_packages;
drop policy if exists "Authenticated can manage reviews" on provider_reviews;

-- ─── Provider read policies (public) ─────────────────────────────────────────
create policy "Anyone can read providers"
  on service_providers for select using (true);

create policy "Anyone can read packages"
  on service_packages for select using (true);

create policy "Anyone can read reviews"
  on provider_reviews for select using (true);

-- ─── Provider write policies (authenticated only — for seeding) ───────────────
create policy "Authenticated can manage providers"
  on service_providers for all using (auth.uid() is not null);

create policy "Authenticated can manage packages"
  on service_packages for all using (auth.uid() is not null);

create policy "Authenticated can manage reviews"
  on provider_reviews for all using (auth.uid() is not null);
