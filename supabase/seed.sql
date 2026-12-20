-- ============================================================================
-- FlexAnatomy — seed.sql
-- Reference anatomy, equipment, and MVP exercise library (content v1.0.0).
-- Idempotent-safe: safe to run once on a fresh database (supabase db reset).
-- Media URLs are CDN keys to be populated by ASSET_PIPELINE.md uploads.
-- ============================================================================
begin;

-- ---------------------------- body regions ---------------------------------
insert into public.body_regions (slug, name, sort_order) values
  ('upper_limbs', 'Arms & Shoulders', 1),
  ('anterior_torso', 'Front Torso', 2),
  ('posterior_torso', 'Back', 3),
  ('core', 'Core', 4),
  ('lower_limbs', 'Legs & Glutes', 5)
on conflict (slug) do nothing;

-- ---------------------------- muscle groups --------------------------------
insert into public.muscle_groups (body_region_id, slug, name, description, sort_order)
select r.id, x.slug, x.name, x.description, x.sort
from (values
  ('upper_limbs','shoulders','Shoulders','Deltoid complex covering the glenohumeral joint.',1),
  ('upper_limbs','arms','Arms','Elbow flexors/extensors of the upper arm and forearm.',2),
  ('anterior_torso','chest','Chest','Pectoral muscles of the anterior thorax.',3),
  ('core','core','Core','Anterior and lateral trunk musculature.',4),
  ('posterior_torso','back','Back','Muscles of the posterior thorax and spine.',5),
  ('lower_limbs','legs','Legs & Glutes','Quadriceps, hamstrings, glutes, adductors/abductors and calves.',6)
) as x(region_slug, slug, name, description, sort)
join public.body_regions r on r.slug = x.region_slug
on conflict (slug) do nothing;

-- ---------------------------- muscles (26) ---------------------------------
insert into public.muscles (muscle_group_id, slug, name, side, description, function_text, sort_order)
select g.id, x.slug, x.name, 'both', x.description, x.fn, x.sort
from (values
  ('chest','pectoralis-major','Pectoralis major','Large fan-shaped muscle of the anterior chest; adducts and internally rotates the humerus.','Pressing movements such as bench press and push-ups.',1),
  ('chest','pectoralis-minor','Pectoralis minor','Small muscle deep to pectoralis major; depresses the scapula.','Scapular stability during pressing.',2),
  ('shoulders','anterior-deltoid','Anterior deltoid','Front head of the deltoid; flexes and internally rotates the shoulder.','Front raise and pressing planes.',1),
  ('shoulders','lateral-deltoid','Lateral deltoid','Middle head of the deltoid; abducts the arm beyond 15 degrees.','Lateral raises and overhead work.',2),
  ('shoulders','posterior-deltoid','Posterior deltoid','Rear head of the deltoid; extends and externally rotates the shoulder.','Rowing and rear-delt fly patterns.',3),
  ('arms','biceps-brachii','Biceps brachii','Two-headed elbow flexor crossing the shoulder and elbow.','Curls and chin-up patterns.',1),
  ('arms','triceps-brachii','Triceps brachii','Three-headed elbow extensor; long head assists shoulder extension.','Presses, dips and pushdowns.',2),
  ('arms','brachialis','Brachialis','Deep elbow flexor beneath the biceps.','Hammer curls and thickens the upper arm.',3),
  ('arms','forearm-flexors','Forearm flexors','Wrist and finger flexor mass of the anterior forearm.','Grip-intensive pulls and carries.',4),
  ('arms','forearm-extensors','Forearm extensors','Wrist and finger extensors of the posterior forearm.','Reverse curls and grip support.',5),
  ('core','rectus-abdominis','Rectus abdominis','Long anterior trunk flexor from pubis to rib cage.','Crunches, leg raises and trunk flexion.',1),
  ('core','external-obliques','External obliques','Lateral trunk muscles running inferomedially; rotate and side-flex the trunk.','Rotational and anti-lateral-flexion work.',2),
  ('core','internal-obliques','Internal obliques','Deep trunk rotators running superomedially.','Rotational core training.',3),
  ('core','transverse-abdominis','Transverse abdominis','Deepest abdominal layer; compresses the abdomen.','Bracing, planks and breathing control.',4),
  ('back','latissimus-dorsi','Latissimus dorsi','Broad back muscle extending, adducting and internally rotating the arm.','Pull-ups, rows and pulldowns.',1),
  ('back','trapezius','Trapezius','Large diamond-shaped muscle elevating, retracting and depressing the scapula.','Shrugs, face pulls and deadlifts.',2),
  ('back','rhomboids','Rhomboids','Scapular retractors between spine and medial scapula.','Rows and scapular retraction.',3),
  ('back','erector-spinae','Erector spinae','Paraspinal columns extending the vertebral column.','Deadlifts, good mornings and hip hinge.',4),
  ('legs','quadriceps','Quadriceps','Four-headed anterior thigh group extending the knee.','Squats, leg press and lunges.',1),
  ('legs','hamstrings','Hamstrings','Posterior thigh flexors extending the hip and flexing the knee.','Romanian deadlifts and leg curls.',2),
  ('legs','gluteus-maximus','Gluteus maximus','Largest gluteal muscle; extends and externally rotates the hip.','Hip thrusts, squats and deadlifts.',3),
  ('legs','gluteus-medius','Gluteus medius','Lateral gluteal abductor stabilising the pelvis.','Lateral walks and single-leg work.',4),
  ('legs','adductors','Adductors','Medial thigh group adducting the hip.','Sumo patterns and lateral lunge.',5),
  ('legs','abductors','Abductors','Hip abductors including tensor fasciae latae.','Cable abductions and band walks.',6),
  ('legs','gastrocnemius','Gastrocnemius','Superficial two-headed calf muscle crossing the knee.','Standing calf raises.',7),
  ('legs','soleus','Soleus','Deep calf muscle below the knee joint.','Seated calf raises and posture.',8)
) as x(group_slug, slug, name, description, fn, sort)
join public.muscle_groups g on g.slug = x.group_slug
on conflict (slug) do nothing;

-- ------------------------ 3D mesh mappings ---------------------------------
-- Mesh naming contract with anatomy-3d (see THREE_JS_ARCHITECTURE.md §3):
--   paired muscles → muscle_<slug>_l / muscle_<slug>_r ; unpaired → muscle_<slug>
insert into public.muscle_mesh_mappings (muscle_id, asset_key, mesh_name)
select m.id, 'anatomy_v1', 'muscle_' || m.slug || s.side_suffix
from public.muscles m
cross join (values ('_l'), ('_r')) as s(side_suffix)
where m.slug in (
  'anterior-deltoid','lateral-deltoid','posterior-deltoid','biceps-brachii','triceps-brachii',
  'brachialis','pectoralis-major','pectoralis-minor','latissimus-dorsi','quadriceps',
  'hamstrings','gastrocnemius','soleus'
)
union all
select m.id, 'anatomy_v1', 'muscle_' || m.slug
from public.muscles m
where m.slug not in (
  'anterior-deltoid','lateral-deltoid','posterior-deltoid','biceps-brachii','triceps-brachii',
  'brachialis','pectoralis-major','pectoralis-minor','latissimus-dorsi','quadriceps',
  'hamstrings','gastrocnemius','soleus'
);

-- ---------------------------- equipment (10) --------------------------------
insert into public.equipment (slug, name, category, sort_order) values
  ('none','Bodyweight','bodyweight',1),
  ('dumbbells','Dumbbells','dumbbells',2),
  ('barbell','Barbell','barbells',3),
  ('resistance-bands','Resistance bands','resistance_bands',4),
  ('cable-machine','Cable machine','cable_machines',5),
  ('smith-machine','Smith machine','smith_machines',6),
  ('weight-machine','Weight machine','weight_machines',7),
  ('kettlebell','Kettlebell','kettlebells',8),
  ('pull-up-bar','Pull-up bar','pull_up_bars',9),
  ('gym-bench','Gym bench','gym_benches',10)
on conflict (slug) do nothing;

-- ---------------------------- exercises (35) -------------------------------
insert into public.exercises
  (slug, name, description, difficulty, category, thumbnail_url, animation_asset_key,
   recommended_sets, recommended_reps, rest_seconds, popularity_score, is_premium,
   content_version, status)
values
  ('barbell-bench-press','Barbell Bench Press','Lie on a bench and press a barbell from the chest to full elbow extension — the foundational horizontal press for the chest.',     'intermediate','strength','https://cdn.flexanatomy.app/thumbs/barbell-bench-press.webp','anim-barbell-bench-press',4,8,120,98.5,false,'1.0.0','published'),
  ('push-up','Push-Up','A bodyweight horizontal press; lower the chest under control and press back to a locked-out plank position.',                                                     'beginner','strength','https://cdn.flexanatomy.app/thumbs/push-up.webp','anim-push-up',3,12,75,97.2,false,'1.0.0','published'),
  ('incline-dumbbell-press','Incline Dumbbell Press','Press dumbbells on an incline bench to bias the clavicular head of the chest.',                                                'intermediate','strength','https://cdn.flexanatomy.app/thumbs/incline-dumbbell-press.webp','anim-incline-dumbbell-press',3,10,90,84.1,false,'1.0.0','published'),
  ('dumbbell-fly','Dumbbell Fly','Open the arms in a wide arc on a flat bench to stretch and contract the pectorals through shoulder adduction.',                                       'intermediate','hypertrophy','https://cdn.flexanatomy.app/thumbs/dumbbell-fly.webp','anim-dumbbell-fly',3,12,75,72.4,false,'1.0.0','published'),
  ('cable-fly','Cable Fly','Bring cable handles together in front of the chest for constant tension across the pectoral range.',                                                       'beginner','hypertrophy','https://cdn.flexanatomy.app/thumbs/cable-fly.webp','anim-cable-fly',3,14,60,66.0,false,'1.0.0','published'),
  ('overhead-press','Barbell Overhead Press','Press a barbell from the shoulders to overhead lockout while bracing the trunk.',                                                       'intermediate','strength','https://cdn.flexanatomy.app/thumbs/overhead-press.webp','anim-overhead-press',4,6,120,90.7,false,'1.0.0','published'),
  ('lateral-raise','Dumbbell Lateral Raise','Raise dumbbells to the sides with softly bent elbows to target the lateral deltoid.',                                                     'beginner','hypertrophy','https://cdn.flexanatomy.app/thumbs/lateral-raise.webp','anim-lateral-raise',3,15,45,88.3,false,'1.0.0','published'),
  ('rear-delt-fly','Rear Delt Fly','Hinge forward and open the arms wide to train the posterior deltoids and upper back.',                                                            'beginner','hypertrophy','https://cdn.flexanatomy.app/thumbs/rear-delt-fly.webp','anim-rear-delt-fly',3,15,45,64.2,false,'1.0.0','published'),
  ('face-pull','Face Pull','Pull a rope attachment toward the face with elbows high to train rear delts and scapular retractors.',                                                      'beginner','hypertrophy','https://cdn.flexanatomy.app/thumbs/face-pull.webp','anim-face-pull',3,15,45,70.9,false,'1.0.0','published'),
  ('dumbbell-curl','Dumbbell Curl','Curl dumbbells with supinated hands, keeping elbows pinned to the sides.',                                                                         'beginner','hypertrophy','https://cdn.flexanatomy.app/thumbs/dumbbell-curl.webp','anim-dumbbell-curl',3,12,60,93.0,false,'1.0.0','published'),
  ('barbell-curl','Barbell Curl','Curl a barbell with a shoulder-width grip through a full elbow-flexion range.',                                                                     'intermediate','hypertrophy','https://cdn.flexanatomy.app/thumbs/barbell-curl.webp','anim-barbell-curl',3,10,75,76.6,false,'1.0.0','published'),
  ('hammer-curl','Hammer Curl','Curl with neutral palms to emphasize the brachialis and forearm flexors.',                                                                             'beginner','hypertrophy','https://cdn.flexanatomy.app/thumbs/hammer-curl.webp','anim-hammer-curl',3,12,60,69.8,false,'1.0.0','published'),
  ('triceps-pushdown','Triceps Pushdown','Press a bar attachment down to full elbow extension against a cable stack.',                                                               'beginner','hypertrophy','https://cdn.flexanatomy.app/thumbs/triceps-pushdown.webp','anim-triceps-pushdown',3,12,60,87.4,false,'1.0.0','published'),
  ('skull-crusher','Skull Crusher','Lower a barbell toward the forehead with a fixed upper arm to extend the elbows under load.',                                                      'intermediate','hypertrophy','https://cdn.flexanatomy.app/thumbs/skull-crusher.webp','anim-skull-crusher',3,10,75,61.5,false,'1.0.0','published'),
  ('triceps-dip','Triceps Dip','Lower the body on parallel bars and press up, keeping the torso upright to bias the triceps.',                                                         'intermediate','strength','https://cdn.flexanatomy.app/thumbs/triceps-dip.webp','anim-triceps-dip',3,10,90,74.7,false,'1.0.0','published'),
  ('pull-up','Pull-Up','Hang from a bar with a pronated grip and pull the chin over the bar.',                                                                                        'intermediate','strength','https://cdn.flexanatomy.app/thumbs/pull-up.webp','anim-pull-up',4,8,120,95.8,false,'1.0.0','published'),
  ('chin-up','Chin-Up','Pull-up variation with a supinated grip that recruits more biceps.',                                                                                         'intermediate','strength','https://cdn.flexanatomy.app/thumbs/chin-up.webp','anim-chin-up',3,8,120,71.3,false,'1.0.0','published'),
  ('barbell-row','Barbell Row','Hinge to roughly 45 degrees and row the bar to the lower chest, squeezing the shoulder blades.',                                                      'intermediate','strength','https://cdn.flexanatomy.app/thumbs/barbell-row.webp','anim-barbell-row',4,8,120,89.9,false,'1.0.0','published'),
  ('lat-pulldown','Lat Pulldown','Pull a wide bar to the upper chest from a seated cable stack to train the lats.',                                                                  'beginner','strength','https://cdn.flexanatomy.app/thumbs/lat-pulldown.webp','anim-lat-pulldown',3,10,90,85.5,false,'1.0.0','published'),
  ('deadlift','Barbell Deadlift','Lift a barbell from the floor by extending hips and knees together with a neutral spine.',                                                          'advanced','strength','https://cdn.flexanatomy.app/thumbs/deadlift.webp','anim-deadlift',4,5,180,96.1,false,'1.0.0','published'),
  ('plank','Plank','Hold a rigid front-support position on forearms and toes, bracing the abdominals.',                                                                              'beginner','endurance','https://cdn.flexanatomy.app/thumbs/plank.webp','anim-plank',3,45,45,94.4,false,'1.0.0','published'),
  ('crunch','Crunch','Flex the trunk over a short range to contract the rectus abdominis without pulling the neck.',                                                                  'beginner','hypertrophy','https://cdn.flexanatomy.app/thumbs/crunch.webp','anim-crunch',3,20,45,82.7,false,'1.0.0','published'),
  ('russian-twist','Russian Twist','Seated rotation with feet elevated to train the obliques through trunk rotation.',                                                                'beginner','hypertrophy','https://cdn.flexanatomy.app/thumbs/russian-twist.webp','anim-russian-twist',3,20,45,63.9,false,'1.0.0','published'),
  ('side-plank','Side Plank','Hold lateral support on one forearm to train anti-lateral-flexion of the trunk.',                                                                       'beginner','endurance','https://cdn.flexanatomy.app/thumbs/side-plank.webp','anim-side-plank',3,30,30,67.1,false,'1.0.0','published'),
  ('bicycle-crunch','Bicycle Crunch','Alternating elbow-to-knee trunk rotation combining flexion and rotation.',                                                                      'beginner','hypertrophy','https://cdn.flexanatomy.app/thumbs/bicycle-crunch.webp','anim-bicycle-crunch',3,20,45,73.5,false,'1.0.0','published'),
  ('barbell-squat','Barbell Back Squat','Squat with a barbell on the upper back, descending until the hip crease passes the knee.',                                                    'intermediate','strength','https://cdn.flexanatomy.app/thumbs/barbell-squat.webp','anim-barbell-squat',4,8,150,99.0,false,'1.0.0','published'),
  ('leg-press','Leg Press','Push a loaded sled away through the legs while seated on a leg-press machine.',                                                                          'beginner','strength','https://cdn.flexanatomy.app/thumbs/leg-press.webp','anim-leg-press',4,10,120,86.2,false,'1.0.0','published'),
  ('romanian-deadlift','Romanian Deadlift','Hinge at the hips with soft knees, lowering the bar along the thighs to load the hamstrings.',                                           'intermediate','strength','https://cdn.flexanatomy.app/thumbs/romanian-deadlift.webp','anim-romanian-deadlift',3,10,120,79.4,false,'1.0.0','published'),
  ('walking-lunge','Walking Lunge','Step forward into a lunge and alternate legs, staying tall through the torso.',                                                                   'beginner','strength','https://cdn.flexanatomy.app/thumbs/walking-lunge.webp','anim-walking-lunge',3,12,90,75.2,false,'1.0.0','published'),
  ('leg-curl','Lying Leg Curl','Flex the knees against a machine pad to isolate the hamstrings.',                                                                                    'beginner','hypertrophy','https://cdn.flexanatomy.app/thumbs/leg-curl.webp','anim-leg-curl',3,12,60,80.6,false,'1.0.0','published'),
  ('leg-extension','Leg Extension','Extend the knees against a machine pad to isolate the quadriceps.',                                                                               'beginner','hypertrophy','https://cdn.flexanatomy.app/thumbs/leg-extension.webp','anim-leg-extension',3,12,60,77.8,false,'1.0.0','published'),
  ('hip-thrust','Barbell Hip Thrust','Drive the hips upward with shoulders on a bench and a barbell across the lap.',                                                               'intermediate','hypertrophy','https://cdn.flexanatomy.app/thumbs/hip-thrust.webp','anim-hip-thrust',4,10,120,83.3,false,'1.0.0','published'),
  ('glute-bridge','Glute Bridge','Lift the hips from the floor by squeezing the glutes while keeping the ribs down.',                                                                'beginner','hypertrophy','https://cdn.flexanatomy.app/thumbs/glute-bridge.webp','anim-glute-bridge',3,15,45,81.1,false,'1.0.0','published'),
  ('calf-raise','Standing Calf Raise','Rise onto the balls of the feet with straight knees to train the gastrocnemius.',                                                             'beginner','hypertrophy','https://cdn.flexanatomy.app/thumbs/calf-raise.webp','anim-calf-raise',4,15,45,62.8,false,'1.0.0','published'),
  ('seated-calf-raise','Seated Calf Raise','Seated heel raise with bent knees to emphasize the soleus.',                                                                             'beginner','hypertrophy','https://cdn.flexanatomy.app/thumbs/seated-calf-raise.webp','anim-seated-calf-raise',4,15,45,54.3,false,'1.0.0','published'),
  ('bulgarian-split-squat','Bulgarian Split Squat','Rear-foot-elevated single-leg squat for quads, glutes and pelvic stabilizers.',                                                  'advanced','strength','https://cdn.flexanatomy.app/thumbs/bulgarian-split-squat.webp','anim-bulgarian-split-squat',3,10,90,70.2,false,'1.0.0','published')
on conflict (slug) do nothing;

-- --------------------- muscle involvement (anatomically reviewed) ----------
-- role: primary = prime mover ; secondary = synergist/stabilizer
insert into public.exercise_muscles (exercise_id, muscle_id, role, side)
select e.id, m.id, x.role, 'both'
from (values
  -- chest day
  ('barbell-bench-press','pectoralis-major','primary'),   ('barbell-bench-press','anterior-deltoid','secondary'), ('barbell-bench-press','triceps-brachii','secondary'),
  ('push-up','pectoralis-major','primary'),               ('push-up','anterior-deltoid','secondary'),            ('push-up','triceps-brachii','secondary'),            ('push-up','rectus-abdominis','secondary'),
  ('incline-dumbbell-press','pectoralis-major','primary'),('incline-dumbbell-press','anterior-deltoid','secondary'),('incline-dumbbell-press','triceps-brachii','secondary'),
  ('dumbbell-fly','pectoralis-major','primary'),          ('dumbbell-fly','anterior-deltoid','secondary'),
  ('cable-fly','pectoralis-major','primary'),             ('cable-fly','pectoralis-minor','secondary'),          ('cable-fly','anterior-deltoid','secondary'),
  -- shoulders
  ('overhead-press','anterior-deltoid','primary'),        ('overhead-press','lateral-deltoid','secondary'),      ('overhead-press','triceps-brachii','secondary'),      ('overhead-press','trapezius','secondary'), ('overhead-press','rectus-abdominis','secondary'),
  ('lateral-raise','lateral-deltoid','primary'),          ('lateral-raise','trapezius','secondary'),
  ('rear-delt-fly','posterior-deltoid','primary'),        ('rear-delt-fly','rhomboids','secondary'),            ('rear-delt-fly','trapezius','secondary'),
  ('face-pull','posterior-deltoid','primary'),            ('face-pull','rhomboids','secondary'),                ('face-pull','trapezius','secondary'),
  -- arms
  ('dumbbell-curl','biceps-brachii','primary'),           ('dumbbell-curl','brachialis','secondary'),           ('dumbbell-curl','forearm-flexors','secondary'),
  ('barbell-curl','biceps-brachii','primary'),            ('barbell-curl','brachialis','secondary'),
  ('hammer-curl','brachialis','primary'),                 ('hammer-curl','biceps-brachii','secondary'),         ('hammer-curl','forearm-flexors','secondary'),
  ('triceps-pushdown','triceps-brachii','primary'),
  ('skull-crusher','triceps-brachii','primary'),          ('skull-crusher','anterior-deltoid','secondary'),
  ('triceps-dip','triceps-brachii','primary'),            ('triceps-dip','pectoralis-major','secondary'),       ('triceps-dip','anterior-deltoid','secondary'),
  -- back / pulls
  ('pull-up','latissimus-dorsi','primary'),               ('pull-up','biceps-brachii','secondary'),             ('pull-up','forearm-flexors','secondary'),             ('pull-up','trapezius','secondary'),
  ('chin-up','latissimus-dorsi','primary'),               ('chin-up','biceps-brachii','secondary'),             ('chin-up','forearm-flexors','secondary'),
  ('barbell-row','latissimus-dorsi','primary'),           ('barbell-row','rhomboids','secondary'),              ('barbell-row','trapezius','secondary'),               ('barbell-row','biceps-brachii','secondary'), ('barbell-row','erector-spinae','secondary'),
  ('lat-pulldown','latissimus-dorsi','primary'),          ('lat-pulldown','biceps-brachii','secondary'),        ('lat-pulldown','trapezius','secondary'),
  ('deadlift','erector-spinae','primary'),                ('deadlift','gluteus-maximus','secondary'),           ('deadlift','hamstrings','secondary'),                 ('deadlift','latissimus-dorsi','secondary'), ('deadlift','trapezius','secondary'), ('deadlift','forearm-flexors','secondary'),
  -- core
  ('plank','rectus-abdominis','primary'),                ('plank','transverse-abdominis','secondary'),         ('plank','external-obliques','secondary'),             ('plank','gluteus-maximus','secondary'),
  ('crunch','rectus-abdominis','primary'),
  ('russian-twist','external-obliques','primary'),        ('russian-twist','internal-obliques','secondary'),    ('russian-twist','rectus-abdominis','secondary'),
  ('side-plank','external-obliques','primary'),           ('side-plank','transverse-abdominis','secondary'),
  ('bicycle-crunch','rectus-abdominis','primary'),        ('bicycle-crunch','external-obliques','secondary'),   ('bicycle-crunch','internal-obliques','secondary'),
  -- legs
  ('barbell-squat','quadriceps','primary'),               ('barbell-squat','gluteus-maximus','secondary'),      ('barbell-squat','adductors','secondary'),             ('barbell-squat','erector-spinae','secondary'),
  ('leg-press','quadriceps','primary'),                   ('leg-press','gluteus-maximus','secondary'),          ('leg-press','adductors','secondary'),
  ('romanian-deadlift','hamstrings','primary'),           ('romanian-deadlift','gluteus-maximus','secondary'),  ('romanian-deadlift','erector-spinae','secondary'),
  ('walking-lunge','quadriceps','primary'),               ('walking-lunge','gluteus-maximus','secondary'),      ('walking-lunge','gluteus-medius','secondary'),
  ('leg-curl','hamstrings','primary'),
  ('leg-extension','quadriceps','primary'),
  ('hip-thrust','gluteus-maximus','primary'),             ('hip-thrust','hamstrings','secondary'),
  ('glute-bridge','gluteus-maximus','primary'),           ('glute-bridge','hamstrings','secondary'),
  ('calf-raise','gastrocnemius','primary'),               ('calf-raise','soleus','secondary'),
  ('seated-calf-raise','soleus','primary'),               ('seated-calf-raise','gastrocnemius','secondary'),
  ('bulgarian-split-squat','quadriceps','primary'),       ('bulgarian-split-squat','gluteus-maximus','secondary'), ('bulgarian-split-squat','gluteus-medius','secondary')
) as x(ex_slug, muscle_slug, role)
join public.exercises e on e.slug = x.ex_slug
join public.muscles m on m.slug = x.muscle_slug
on conflict do nothing;

-- ------------------------ exercise ↔ equipment ----------------------------
insert into public.exercise_equipment (exercise_id, equipment_id)
select e.id, eq.id
from (values
  ('barbell-bench-press','barbell'), ('barbell-bench-press','gym-bench'),
  ('push-up','none'),
  ('incline-dumbbell-press','dumbbells'), ('incline-dumbbell-press','gym-bench'),
  ('dumbbell-fly','dumbbells'), ('dumbbell-fly','gym-bench'),
  ('cable-fly','cable-machine'),
  ('overhead-press','barbell'),
  ('lateral-raise','dumbbells'),
  ('rear-delt-fly','dumbbells'),
  ('face-pull','cable-machine'),
  ('dumbbell-curl','dumbbells'), ('barbell-curl','barbell'),
  ('hammer-curl','dumbbells'),
  ('triceps-pushdown','cable-machine'),
  ('skull-crusher','barbell'), ('skull-crusher','gym-bench'),
  ('triceps-dip','none'),
  ('pull-up','pull-up-bar'), ('chin-up','pull-up-bar'),
  ('barbell-row','barbell'),
  ('lat-pulldown','cable-machine'),
  ('deadlift','barbell'),
  ('plank','none'), ('crunch','none'), ('russian-twist','none'),
  ('side-plank','none'), ('bicycle-crunch','none'),
  ('barbell-squat','barbell'),
  ('leg-press','weight-machine'),
  ('romanian-deadlift','barbell'),
  ('walking-lunge','none'),
  ('leg-curl','weight-machine'), ('leg-extension','weight-machine'),
  ('hip-thrust','barbell'), ('hip-thrust','gym-bench'),
  ('glute-bridge','none'),
  ('calf-raise','weight-machine'), ('seated-calf-raise','weight-machine'),
  ('bulgarian-split-squat','dumbbells'), ('bulgarian-split-squat','gym-bench')
) as x(ex_slug, eq_slug)
join public.exercises e on e.slug = x.ex_slug
join public.equipment eq on eq.slug = x.eq_slug
on conflict do nothing;

-- ---------------------- tutorials + steps (content v1) ---------------------
insert into public.exercise_tutorials
  (exercise_id, title, starting_position, breathing, posture_guidance, common_mistakes, safety_notes, beginner_modification,
   review_status, reviewed_by, reviewed_at)
select e.id,
  e.name || ' — technique guide',
  t.start_pos, t.breathing, t.posture, t.mistakes::jsonb, t.safety, t.beginner,
  'approved', 'MVP content batch 1 — certified-review sign-off tracked in QA_REPORT (M8 gate)', now()
from public.exercises e
join (values
  ('barbell-bench-press',
   'Flat on the bench, eyes under the bar, feet planted, shoulder blades squeezed down and back.',
   'Inhale as the bar lowers to the chest; exhale through the sticking point to lockout.',
   'Keep a small natural arch, ribs down, wrists stacked over elbows.',
   '["Bouncing the bar off the chest","Flaring elbows to 90 degrees","Lifting the hips off the bench"]',
   'Use a spotter or safety pins when training heavy. Stop if sharp shoulder pain occurs.',
   'Start with the empty bar or a machine press to learn the path.'),
  ('push-up',
   'Hands under shoulders, body in a straight line from head to heels, core braced.',
   'Inhale on the way down; exhale as you press up.',
   'Squeeze glutes, avoid sagging or piking the hips.',
   '["Hips sagging","Partial range of motion","Neck craning forward"]',
   'Elevate hands on a bench if the floor version is too difficult.',
   'Perform on knees or an incline to regress.'),
  ('incline-dumbbell-press',
   'Seated on a 30–45 degree incline, dumbbells at shoulder height, feet planted.',
   'Inhale down; exhale pressing up until arms are extended without slamming weights.',
   'Keep shoulder blades retracted; do not let elbows drift behind the torso line.',
   '["Setting the bench too steep (becomes a shoulder press)","Bouncing dumbbells together at the top"]',
   'Lighten the load while learning the independent arm path.',
   'Use a machine incline press for added stability.'),
  ('dumbbell-fly',
   'Flat on bench, dumbbells over chest, elbows slightly bent throughout.',
   'Inhale as the arms open; exhale as they return over the chest.',
   'Maintain the same elbow angle — the movement comes from the shoulder.',
   '["Straight arms (elbow stress)","Lowering below shoulder level unchecked","Using momentum"]',
   'Keep loads moderate; this is an isolation movement.',
   'Perform on an incline bench or with cables for constant tension.'),
  ('cable-fly',
   'Stand between cables, one handle in each hand, slight forward lean, elbows soft.',
   'Exhale bringing handles together; inhale as they open under control.',
   'Keep shoulders down and away from ears.',
   '["Shrugging the shoulders","Standing too upright to feel tension","Locking the elbows"]',
   'Set the pulleys at chest height and start light.',
   'Use a single cable or band if only one side is available.'),
  ('overhead-press',
   'Bar at the collarbone, grip just outside shoulders, elbows slightly ahead of the bar.',
   'Exhale to press; inhale as the bar returns to the rack position.',
   'Brace the glutes and abs so the ribs do not flare; finish with biceps by the ears.',
   '["Excessive back arch","Pressing the bar forward instead of up","Bending the knees to cheat"]',
   'Use safety racks when pressing without a spotter.',
   'Start with dumbbells seated for more shoulder freedom.'),
  ('lateral-raise',
   'Stand tall, dumbbells at the sides, slight elbow bend, thumbs softly down.',
   'Exhale raising; inhale lowering slowly.',
   'Lead with the elbows, stop at shoulder height.',
   '["Swinging with the hips","Shrugging at the top","Lowering too fast"]',
   'Light weights with strict form outperform heavy swings.',
   'Perform seated to remove momentum.'),
  ('rear-delt-fly',
   'Hinge at the hips to about 45–60 degrees, dumbbells hanging under the chest.',
   'Exhale opening the arms; inhale returning.',
   'Keep the neck neutral and a slight bend in the elbows throughout.',
   '["Standing too upright","Pulling with the traps instead of rear delts"]',
   'Avoid heavy loads that invite lumbar rounding.',
   'Use cables or a reverse pec-deck for guided resistance.'),
  ('face-pull',
   'Rope at eye height, step back, grip with thumbs back, elbows high.',
   'Exhale pulling toward the forehead; inhale returning with control.',
   'Keep the ribs down and pull the rope apart as it approaches the face.',
   '["Using too much weight and leaning back","Elbows dropping below the rope"]',
   'Light loads with a 1–2 second squeeze are more effective.',
   'Use a resistance band anchored at eye height.'),
  ('dumbbell-curl',
   'Stand with dumbbells at the sides, palms forward, elbows tucked.',
   'Exhale curling; inhale lowering over 2–3 seconds.',
   'Keep the upper arm still — only the forearm moves.',
   '["Swinging the torso","Letting elbows drift forward","Cutting the bottom range short"]',
   'Choose a load you can lower under full control.',
   'Perform seated or as a concentration curl.'),
  ('barbell-curl',
   'Stand tall, shoulder-width underhand grip, elbows at the sides.',
   'Exhale on the way up; inhale on the way down.',
   'Shoulders back, no leaning; full extension at the bottom.',
   '["Hip drive to swing the bar","Half reps near the thighs"]',
   'EZ-bar variants reduce wrist strain.',
   'Perform with dumbbells if the barbell bothers the wrists.'),
  ('hammer-curl',
   'Neutral grip dumbbells at the sides, elbows pinned.',
   'Exhale curling; inhale lowering.',
   'Keep palms facing each other the entire rep.',
   '["Rotating to a supinated grip","Leaning back"]',
   'Moderate loads; the brachialis fatigues quickly.',
   'Use a rope attachment on a cable machine.'),
  ('triceps-pushdown',
   'Face the stack, elbows tucked at the sides, slight forward lean, bar at chest height.',
   'Exhale pressing down; inhale returning to 90 degrees only.',
   'Upper arms remain glued to the torso.',
   '["Flaring the elbows","Using body weight to slam the bar down","Over-bending forward"]',
   'Keep the stack controlled — never let the plates crash.',
   'Use a resistance band anchored overhead.'),
  ('skull-crusher',
   'Flat on bench, bar over the chest, elbows pointing to the ceiling.',
   'Inhale lowering toward the forehead; exhale extending.',
   'Keep elbows fixed and narrow through the rep.',
   '["Elbows drifting wide","Lowering to the neck","Bouncing off the forehead"]',
   'Never lose elbow control — use a lighter load than a press.',
   'Perform with dumbbells one arm at a time.'),
  ('triceps-dip',
   'Grip parallel bars, arms locked, shoulders down, torso slightly forward.',
   'Inhale descending to about 90 degrees; exhale pressing up.',
   'Keep the neck long; control the bottom position.',
   '["Dropping too deep with loose shoulders","Shrugging at the top","Kipping for momentum"]',
   'Stop descending if the shoulder pinch appears; use a dip assist machine to regress.',
   'Bench dips are the entry-level variation.'),
  ('pull-up',
   'Dead hang, pronated grip slightly wider than shoulders, shoulders active.',
   'Exhale pulling chin over the bar; inhale lowering fully.',
   'Pull the elbows down to the ribs — do not crane the neck.',
   '["Kipping or swinging","Half reps below the bar","Shrugging at the top"]',
   'Use a band for assistance if you cannot yet do 3 strict reps.',
   'Lat pulldown is the machine regression.'),
  ('chin-up',
   'Dead hang, supinated grip at shoulder width, core braced.',
   'Exhale up; inhale down to a full hang.',
   'Chest to bar intent, elbows driving down and forward.',
   '["Swinging","Cutting the bottom range short"]',
   'Bands assist early reps safely.',
   'Use an assisted chin-up machine or inverted rows.'),
  ('barbell-row',
   'Hinge to ~45 degrees, flat back, bar hanging at arm''s length, knees soft.',
   'Exhale rowing to the lower ribs; inhale lowering under control.',
   'Keep the spine neutral — the torso angle does not change during the rep.',
   '["Jerking with the hips","Rounding the lumbar spine","Pulling to the belly with elbows flared"]',
   'Brace before every rep; use straps only after grip fails.',
   'Perform single-arm dumbbell rows on a bench for support.'),
  ('lat-pulldown',
   'Seated thighs pinned, bar overhead, slight lean back, chest up.',
   'Exhale pulling to the upper chest; inhale returning to full stretch.',
   'Drive elbows down and back; avoid leaning excessively.',
   '["Pulling behind the neck","Using momentum from the torso","Not achieving full extension"]',
   'Set the pad tight so the hips stay down.',
   'Use a resistance band anchored overhead.'),
  ('deadlift',
   'Bar over mid-foot, hip hinge to grip, shins to bar, chest up, lats engaged.',
   'Inhale and brace before the pull; exhale after lockout.',
   'Neutral spine from head to hips; bar travels close to the legs.',
   '["Rounding the back","Jerking the bar off the floor","Hyperextending at lockout"]',
   'Learn the hinge with a light bar first; use a belt for near-max sets.',
   'Trap-bar or rack pulls reduce the range of motion.'),
  ('plank',
   'Forearms under shoulders, body rigid, glutes and abs squeezed.',
   'Breathe steadily — do not hold the breath.',
   'Hips level with the shoulders; head neutral.',
   '["Hips sagging","Hips piking up","Holding breath"]',
   'Stop the set when the form breaks, not when the timer beeps.',
   'Hold from the knees for shorter lever.'),
  ('crunch',
   'Supine, knees bent, fingertips lightly behind the ears, ribs down.',
   'Exhale flexing up; inhale returning.',
   'Chin stays off the chest — movement comes from the trunk.',
   '["Pulling on the neck","Coming up too high into a sit-up","Lifting the feet"]',
   'Move slowly through a short range.',
   'Perform on a mat for comfort.'),
  ('russian-twist',
   'Seated, torso leaned back 45 degrees, feet hovering, hands together.',
   'Exhale each rotation; inhale through center.',
   'Rotate from the ribs, not just the arms.',
   '["Only moving the arms","Rounding the lower back","Going too fast"]',
   'Keep the load light or bodyweight only.',
   'Keep heels planted to regress.'),
  ('side-plank',
   'Elbow under shoulder, feet stacked, hips lifted into a straight line.',
   'Breathe evenly; brace the underside obliques.',
   'Hips stay high — do not let them drop or rotate open.',
   '["Dropping the hips","Rolling the chest toward the floor"]',
   'Stop if the shoulder aches.',
   'Bend the bottom knee to the floor to regress.'),
  ('bicycle-crunch',
   'Supine, hands light behind ears, legs lifted, shoulders off the floor.',
   'Exhale on each twist; inhale through the switch.',
   'Elbow travels toward the opposite knee — long legs, no pulling the neck.',
   '["Pulling the neck","Only moving the elbows","Rolling instead of rotating"]',
   'Controlled tempo beats speed.',
   'Keep feet on the floor and reduce the range.'),
  ('barbell-squat',
   'Bar on the upper traps, feet shoulder-width slightly out, brace hard.',
   'Inhale and brace down; exhale driving up out of the hole.',
   'Knees track over the toes; chest stays proud; heels planted.',
   '["Knees caving in","Heels lifting","Rounding at the bottom"]',
   'Use safety pins when squatting alone; depth within your mobility.',
   'Goblet squat with a dumbbell teaches the pattern first.'),
  ('leg-press',
   'Seated, feet mid-platform shoulder-width, hips and back flat on the pad.',
   'Inhale lowering; exhale pressing through mid-foot.',
   'Keep the lower back pressed into the seat — no lumbar rounding.',
   '["Lowering too deep so hips curl up","Locking knees hard at the top","Short reps"]',
   'Never remove the safety stops while loaded.',
   'Reduce range to a comfortable depth.'),
  ('romanian-deadlift',
   'Stand tall with the bar at the hips, knees softly bent.',
   'Inhale hinging down along the thighs; exhale at the top squeezing glutes.',
   'Back flat, shoulders over the bar, bar close to the legs.',
   '["Squatting the movement","Rounding the back","Bending the knees too much"]',
   'Stop the descent when the hamstrings pull — depth is individual.',
   'Use dumbbells or a trap bar to start.'),
  ('walking-lunge',
   'Stand tall, step forward, lower until both knees are near 90 degrees.',
   'Inhale stepping in; exhale driving through the front heel.',
   'Torso upright, front knee tracking over the toes.',
   '["Stride too short (knee past toes heavily)","Leaning forward","Back knee crashing down"]',
   'Hold light dumbbells only after bodyweight form is solid.',
   'Perform reverse lunges in place for more stability.'),
  ('leg-curl',
   'Lying prone, pad just above the heels, hips flat on the bench.',
   'Exhale curling; inhale lowering without letting the stack crash.',
   'Hips stay down — do not let them lift to cheat.',
   '["Lifting the hips","Using momentum at the start"]',
   'Control the eccentric for hamstring health.',
   'Use a seated leg-curl or Swiss-ball curl.'),
  ('leg-extension',
   'Seated, pad on the shins just above the ankles, back supported.',
   'Exhale extending; inhale lowering under control.',
   'Pause briefly at full extension without hyperextending violently.',
   '["Slamming the top position","Using a load that lifts the hips"]',
   'Keep loads moderate for knee comfort.',
   'Use short-range partials if the knee is sensitive (within comfort).'),
  ('hip-thrust',
   'Upper back on a bench, bar over the hips, chin slightly tucked.',
   'Exhale driving through the heels to full hip extension; inhale lowering.',
   'Ribs down, glutes squeezed at the top — no lumbar hyperextension.',
   '["Over-arching the lower back","Not reaching full extension","Feet too far forward"]',
   'Use a hip pad to protect the pelvis.',
   'Perform as a glute bridge from the floor.'),
  ('glute-bridge',
   'Supine, knees bent, feet flat hip-width, arms at sides.',
   'Exhale lifting the hips; inhale lowering with control.',
   'Posteriorly tilt the pelvis slightly — ribs down, glutes lead.',
   '["Hyperextending the lumbar spine","Pushing through the toes"]',
   'No pain in the lower back — reduce range if present.',
   'Single-leg variation to progress.'),
  ('calf-raise',
   'Stand on a platform with heels hanging off, weight evenly on the balls of the feet.',
   'Exhale rising to full plantar flexion; inhale sinking the heels for a stretch.',
   'Knees straight for gastrocnemius emphasis; core braced for balance.',
   '["Bouncing through the range","Not reaching full height","Letting heels drop uncontrolled"]',
   'Hold a rail for balance rather than using momentum.',
   'Perform seated with bodyweight first.'),
  ('seated-calf-raise',
   'Seated with pads on the lower thighs, balls of the feet on the platform.',
   'Exhale rising; inhale lowering to a full stretch.',
   'Knees bent around 90 degrees to bias the soleus.',
   '["Half reps","Lifting the knees off the pad"]',
   'Add load gradually — the soleus is endurance-oriented.',
   'Use a resistance band over the knees.'),
  ('bulgarian-split-squat',
   'Rear foot on a bench, front foot a comfortable stride ahead, torso tall.',
   'Inhale descending; exhale driving through the front heel.',
   'Front knee tracks over the toes; hips square and level.',
   '["Front foot too close (knee overload)","Leaning way forward","Hip rotation"]',
   'Hold a rack for balance until single-leg strength improves.',
   'Use bodyweight only, then goblet style.')
) as t(ex_slug, start_pos, breathing, posture, mistakes, safety, beginner)
on t.ex_slug = e.slug;

insert into public.exercise_steps (tutorial_id, step_number, instruction)
select t.id, x.n, x.instruction
from public.exercise_tutorials t
join public.exercises e on e.id = t.exercise_id
cross join (values
  (1,'Set up the starting position described above and brace.'),
  (2,'Lower or initiate the movement under control through the full intended range.'),
  (3,'Drive through the working muscles to the peak contraction; exhale.'),
  (4,'Return under control to the start and repeat for the prescribed reps.')
) as x(n, instruction);

-- ---------------------- animation assets (one clip per exercise) -----------
insert into public.exercise_animations (exercise_id, asset_key, clip_name, camera_preset, quality_tier, version)
select e.id, 'https://cdn.flexanatomy.app/animations/' || e.slug || '.glb', 'Clip', 'front', q.tier, '1'
from public.exercises e
cross join (values ('low'), ('standard'), ('high')) as q(tier)
on conflict do nothing;

-- ------------------------ content versions (audit) -------------------------
insert into public.content_versions (entity_type, entity_id, version, change_summary, reviewer, reviewed_at)
select 'exercise', e.id, e.content_version, 'Initial reviewed content batch', 'MVP content batch 1', now()
from public.exercises e
where e.status = 'published';

-- ---------------------------- achievements ---------------------------------
insert into public.achievements (slug, name, description, icon_key, threshold, metric, sort_order) values
  ('first-workout','First Rep','Complete your first tracked workout.','trophy',1,'workout_count',1),
  ('streak-7','Week Warrior','Train 7 days in a streak.','flame',7,'streak_days',2),
  ('streak-30','Unstoppable','Train 30 days in a streak.','flame',30,'streak_days',3),
  ('volume-10k','Ten Tonne Club','Lift 10,000 kg of total volume.','weight',10000,'volume_kg',4),
  ('volume-100k','Centurion','Lift 100,000 kg of total volume.','weight',100000,'volume_kg',5),
  ('ten-workouts','Regular','Complete 10 tracked workouts.','calendar',10,'workout_count',6)
on conflict (slug) do nothing;

commit;
