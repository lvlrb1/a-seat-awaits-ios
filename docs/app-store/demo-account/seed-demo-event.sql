-- Seeds the App Review demo account with a realistic, fully seated wedding.
--
-- What it creates for the account named in v_email:
--   - one Premium Event Pass (complimentary, $0), attached to the event, so the
--     reviewer sees every paid feature (AI import, collaborators, export);
--   - the event "Emma & James's Wedding": a 60 x 44 ft ballroom, a head table,
--     eight rounds of eight, a dance floor, band, bar, cake and gift tables;
--   - 72 guests in six groups with partners, dietary notes and every seat
--     assigned (a finished seating chart), and a guest QR link.
--
-- Creating a SECOND event in the app then needs a purchase, which is where the
-- reviewer can exercise in-app purchase in the sandbox.
--
-- Safe to re-run: it does nothing if the account already has this event.
-- It touches only rows owned by that one account. Run it in the Supabase SQL
-- editor (it needs to bypass RLS, like any seed). Verified on staging.
--
-- To remove the demo data later: delete the event (cascades to guests, tables,
-- rooms, shapes) and the pass with apple_transaction_id = 'app-review-demo-pass'.

do $$
declare
  v_email      text := 'ios-reviewer@aseatawaits.com';
  v_event_name text := 'Emma & James''s Wedding';
  v_user  uuid;
  v_event uuid;
  v_pass  uuid;
  v_table uuid;
  v_table_ids jsonb := '{}'::jsonb;
  r record;
  v_guests jsonb := '[{"name":"Emma Carter","grp":"Wedding Party","tbl":"Head Table","partner":"James Bennett"},{"name":"James Bennett","grp":"Wedding Party","tbl":"Head Table","partner":"Emma Carter"},{"name":"Sophie Carter","grp":"Wedding Party","tbl":"Head Table","notes":"Maid of honor"},{"name":"Liam Ortiz","grp":"Wedding Party","tbl":"Head Table","notes":"Best man"},{"name":"Priya Patel","grp":"Wedding Party","tbl":"Head Table","diet":"Vegetarian"},{"name":"Marcus Lee","grp":"Wedding Party","tbl":"Head Table"},{"name":"Chloe Bennett","grp":"Wedding Party","tbl":"Head Table"},{"name":"Daniel Brooks","grp":"Wedding Party","tbl":"Head Table"},{"name":"Margaret Carter","grp":"Bride''s Family","tbl":"Table 1","partner":"Paul Carter"},{"name":"Paul Carter","grp":"Bride''s Family","tbl":"Table 1","partner":"Margaret Carter"},{"name":"Rose Carter","grp":"Bride''s Family","tbl":"Table 1","notes":"Grandmother of the bride. Seat near the aisle."},{"name":"Joseph Carter","grp":"Bride''s Family","tbl":"Table 1","partner":"Linda Carter"},{"name":"Linda Carter","grp":"Bride''s Family","tbl":"Table 1","diet":"Gluten-free","partner":"Joseph Carter"},{"name":"Hannah Carter","grp":"Bride''s Family","tbl":"Table 1"},{"name":"Owen Carter","grp":"Bride''s Family","tbl":"Table 1"},{"name":"Alex Carter","grp":"Bride''s Family","tbl":"Table 1","diet":"Vegetarian"},{"name":"Diane Bennett","grp":"Groom''s Family","tbl":"Table 2","partner":"Robert Bennett"},{"name":"Robert Bennett","grp":"Groom''s Family","tbl":"Table 2","partner":"Diane Bennett"},{"name":"Grace Bennett","grp":"Groom''s Family","tbl":"Table 2"},{"name":"Henry Bennett","grp":"Groom''s Family","tbl":"Table 2"},{"name":"Minh Nguyen","grp":"Groom''s Family","tbl":"Table 2","partner":"An Nguyen"},{"name":"An Nguyen","grp":"Groom''s Family","tbl":"Table 2","diet":"Shellfish allergy","partner":"Minh Nguyen"},{"name":"Bao Nguyen","grp":"Groom''s Family","tbl":"Table 2"},{"name":"Ruth Bennett","grp":"Groom''s Family","tbl":"Table 2","notes":"Grandmother of the groom"},{"name":"Thomas Whitfield","grp":"Bride''s Family","tbl":"Table 3","partner":"Elena Whitfield"},{"name":"Elena Whitfield","grp":"Bride''s Family","tbl":"Table 3","partner":"Thomas Whitfield"},{"name":"Nora Whitfield","grp":"Bride''s Family","tbl":"Table 3"},{"name":"Caleb Whitfield","grp":"Bride''s Family","tbl":"Table 3"},{"name":"Isabel Moreno","grp":"Bride''s Family","tbl":"Table 3","partner":"Diego Moreno"},{"name":"Diego Moreno","grp":"Bride''s Family","tbl":"Table 3","partner":"Isabel Moreno"},{"name":"Lucia Moreno","grp":"Bride''s Family","tbl":"Table 3","diet":"Vegan"},{"name":"Mateo Moreno","grp":"Bride''s Family","tbl":"Table 3"},{"name":"Patrick Sullivan","grp":"Groom''s Family","tbl":"Table 4","partner":"Maeve Sullivan"},{"name":"Maeve Sullivan","grp":"Groom''s Family","tbl":"Table 4","partner":"Patrick Sullivan"},{"name":"Declan Sullivan","grp":"Groom''s Family","tbl":"Table 4"},{"name":"Fiona Sullivan","grp":"Groom''s Family","tbl":"Table 4","diet":"Vegetarian"},{"name":"Walter Bennett","grp":"Groom''s Family","tbl":"Table 4","partner":"Joan Bennett"},{"name":"Joan Bennett","grp":"Groom''s Family","tbl":"Table 4","partner":"Walter Bennett"},{"name":"Eric Bennett","grp":"Groom''s Family","tbl":"Table 4"},{"name":"Tessa Bennett","grp":"Groom''s Family","tbl":"Table 4"},{"name":"Tom Alvarez","grp":"College Friends","tbl":"Table 5","partner":"Dana Alvarez"},{"name":"Dana Alvarez","grp":"College Friends","tbl":"Table 5","partner":"Tom Alvarez"},{"name":"David Chen","grp":"College Friends","tbl":"Table 5","partner":"Mei Chen"},{"name":"Mei Chen","grp":"College Friends","tbl":"Table 5","diet":"Vegetarian","partner":"David Chen"},{"name":"Rachel Kim","grp":"College Friends","tbl":"Table 5"},{"name":"Jordan Avery","grp":"College Friends","tbl":"Table 5"},{"name":"Sam Okafor","grp":"College Friends","tbl":"Table 5","diet":"Nut allergy"},{"name":"Olivia Brown","grp":"College Friends","tbl":"Table 5"},{"name":"Noah Fischer","grp":"College Friends","tbl":"Table 6","partner":"Lena Fischer"},{"name":"Lena Fischer","grp":"College Friends","tbl":"Table 6","partner":"Noah Fischer"},{"name":"Aisha Rahman","grp":"College Friends","tbl":"Table 6","partner":"Karim Rahman"},{"name":"Karim Rahman","grp":"College Friends","tbl":"Table 6","partner":"Aisha Rahman"},{"name":"Ben Hartley","grp":"College Friends","tbl":"Table 6"},{"name":"Zoe Martin","grp":"College Friends","tbl":"Table 6","diet":"Gluten-free"},{"name":"Ethan Park","grp":"College Friends","tbl":"Table 6"},{"name":"Maya Shah","grp":"College Friends","tbl":"Table 6","diet":"Vegetarian"},{"name":"Jess Haddad","grp":"Work Friends","tbl":"Table 7","partner":"Omar Haddad"},{"name":"Omar Haddad","grp":"Work Friends","tbl":"Table 7","partner":"Jess Haddad"},{"name":"Nina Brooks","grp":"Work Friends","tbl":"Table 7","partner":"Sam Brooks"},{"name":"Sam Brooks","grp":"Work Friends","tbl":"Table 7","partner":"Nina Brooks"},{"name":"Victor Lindqvist","grp":"Work Friends","tbl":"Table 7"},{"name":"Carmen Reyes","grp":"Work Friends","tbl":"Table 7"},{"name":"Hugo Laurent","grp":"Work Friends","tbl":"Table 7","diet":"Vegan"},{"name":"Ivy Tanaka","grp":"Work Friends","tbl":"Table 7"},{"name":"George Papadakis","grp":"Neighbors","tbl":"Table 8","partner":"Helen Papadakis"},{"name":"Helen Papadakis","grp":"Neighbors","tbl":"Table 8","partner":"George Papadakis"},{"name":"Anita Desai","grp":"Neighbors","tbl":"Table 8","partner":"Raj Desai"},{"name":"Raj Desai","grp":"Neighbors","tbl":"Table 8","diet":"Vegetarian","partner":"Anita Desai"},{"name":"Cora Jensen","grp":"Neighbors","tbl":"Table 8"},{"name":"Miles Turner","grp":"Neighbors","tbl":"Table 8"},{"name":"Beatrice Ford","grp":"Neighbors","tbl":"Table 8"},{"name":"Felix Romano","grp":"Neighbors","tbl":"Table 8"}]'::jsonb;
begin
  select id into v_user from auth.users where lower(email) = lower(v_email);
  if v_user is null then
    raise exception 'No account found for %', v_email;
  end if;

  if exists (select 1 from public.events where owner_id = v_user and name = v_event_name) then
    raise notice 'Demo event already exists for %, nothing to do.', v_email;
    return;
  end if;

  -- 1. A complimentary Premium pass (the event-creation trigger claims the
  --    oldest unattached pass for the new event).
  select id into v_pass from public.event_passes
   where user_id = v_user and apple_transaction_id = 'app-review-demo-pass';
  if v_pass is null then
    insert into public.event_passes
      (user_id, tier, guest_cap, amount_paid_cents, currency, provider, apple_transaction_id, purchased_at)
    values
      (v_user, 'premium', 500, 0, 'usd', 'apple', 'app-review-demo-pass', now())
    returning id into v_pass;
  end if;

  -- 2. The event.
  insert into public.events
    (owner_id, name, date, location, description, qr_code_token, room_width_ft, room_height_ft)
  values
    (v_user, v_event_name, timestamptz '2027-06-12 17:00:00-05', 'The Astorian, Houston',
     'Reception seating for 72 guests.', replace(gen_random_uuid()::text, '-', ''), 60, 44)
  returning id into v_event;

  update public.event_passes set event_id = v_event
   where id = v_pass and event_id is distinct from v_event;

  -- 3. The room (24 px = 1 ft, the same scale the editors use).
  insert into public.floorplan_rooms (event_id, name, width_ft, height_ft, position_x, position_y, sort_order)
  values (v_event, 'Grand Ballroom', 60, 44, 0, 0, 0);

  -- 4. Tables.
  for r in
    select * from jsonb_to_recordset('[{"name": "Head Table", "shape": "rectangle", "capacity": 8, "x": 624, "y": 150, "w": 192, "h": 60}, {"name": "Table 1", "shape": "circle", "capacity": 8, "x": 110, "y": 270, "w": 120, "h": 120}, {"name": "Table 2", "shape": "circle", "capacity": 8, "x": 310, "y": 270, "w": 120, "h": 120}, {"name": "Table 3", "shape": "circle", "capacity": 8, "x": 110, "y": 500, "w": 120, "h": 120}, {"name": "Table 4", "shape": "circle", "capacity": 8, "x": 310, "y": 500, "w": 120, "h": 120}, {"name": "Table 5", "shape": "circle", "capacity": 8, "x": 1010, "y": 270, "w": 120, "h": 120}, {"name": "Table 6", "shape": "circle", "capacity": 8, "x": 1210, "y": 270, "w": 120, "h": 120}, {"name": "Table 7", "shape": "circle", "capacity": 8, "x": 1010, "y": 500, "w": 120, "h": 120}, {"name": "Table 8", "shape": "circle", "capacity": 8, "x": 1210, "y": 500, "w": 120, "h": 120}]'::jsonb)
      as t(name text, shape text, capacity int, x float8, y float8, w float8, h float8)
  loop
    insert into public.tables (event_id, name, capacity, shape, position_x, position_y, rotation, width, height, is_custom)
    values (v_event, r.name, r.capacity, r.shape::public.table_shape, r.x, r.y, 0, r.w, r.h, false)
    returning id into v_table;
    v_table_ids := v_table_ids || jsonb_build_object(r.name, v_table);
  end loop;

  -- 5. Dance floor, band, bar, cake, gifts.
  insert into public.shapes (event_id, name, type, position_x, position_y, rotation, width, height)
  select v_event, s.name, s.type::public.shape_type, s.x, s.y, 0, s.w, s.h
    from jsonb_to_recordset('[{"name": "Band", "type": "rectangle", "x": 576, "y": 36, "w": 288, "h": 72}, {"name": "Dance Floor", "type": "square", "x": 552, "y": 300, "w": 336, "h": 288}, {"name": "Bar", "type": "rectangle", "x": 600, "y": 760, "w": 240, "h": 60}, {"name": "Cake", "type": "circle", "x": 180, "y": 740, "w": 72, "h": 72}, {"name": "Gifts", "type": "rectangle", "x": 1180, "y": 746, "w": 144, "h": 60}]'::jsonb)
      as s(name text, type text, x float8, y float8, w float8, h float8);

  -- 6. Guests, every one seated.
  insert into public.guests (event_id, table_id, name, group_name, dietary_preference, notes)
  select v_event, (v_table_ids ->> g.tbl)::uuid, g.name, g.grp, g.diet, g.notes
    from jsonb_to_recordset(v_guests)
      as g(name text, grp text, tbl text, diet text, partner text, notes text);

  -- 7. Couples (partner links keep them together in auto-seat).
  update public.guests a
     set partner_id = b.id
    from jsonb_to_recordset(v_guests)
           as g(name text, grp text, tbl text, diet text, partner text, notes text),
         public.guests b
   where a.event_id = v_event and b.event_id = v_event
     and a.name = g.name and g.partner is not null and b.name = g.partner;

  raise notice 'Seeded % for % (event %, pass %).', v_event_name, v_email, v_event, v_pass;
end $$;
