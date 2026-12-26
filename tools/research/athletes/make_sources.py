#!/usr/bin/env python3
"""Makes iOS/Heat/athlete-sources.json (the page "Athlete sources" in Heat) from the research files in this folder.
Checks that every source of every athlete plan is in it. Run again after a change of a research file or of an athlete plan."""
import json, re, os
H = os.path.dirname(os.path.abspath(__file__)); R = os.path.join(H, '../../..')
# id, name, sport, research files, what is known (short), claims with no good origin
A = [
 ('ronaldo', 'Cristiano Ronaldo', 'soccer', ['ronaldo-strength', 'ronaldo-mobility'],
  'The best sources are his own videos from 2020 and his strength coach at Manchester United, Mick Clegg. His later clubs published no session with exercises and sets.',
  ['3,000 sit-ups a day: false. He told the newspaper Marca in 2017 that he plans 3 or 4 core sessions a week, and maybe not 1,000 in total.',
   'Tables called "Ronaldo workout" with sets and repetitions: no origin was found.', 'Pilates as a fixed part of his training: no words from him or from a trainer were found.']),
 ('messi', 'Lionel Messi', 'soccer', ['messi'],
  'No trainer and no club has published his gym plan. The sources say who works with him and when, not which exercises he does.',
  ['The "Messi speed workout" is not his own. Coach Craig Friedman made it for a magazine.', 'One hour of stretching each day: no origin. The nearest fact is his physiotherapist, who worked with him before and after each training session.']),
 ('salah-lewandowski', 'Mohamed Salah and Robert Lewandowski', 'soccer', ['salah-lewandowski'],
  'The sources describe their own clips and interviews. No full gym plan is published for either player.',
  ['The Lewandowski plan with Russian twists and side planks on fitness sites: no source is given.']),
 ('mbappe-neymar', 'Kylian Mbappé and Neymar', 'soccer', ['mbappe-neymar'],
  'No trainer of either player has published a list of exercises. Heat has no plan for them.',
  ['The "Mbappé workout" with 5 gym days comes from one article, which says itself that a part of it is estimated.']),
 ('modric-vandijk', 'Luka Modrić (with notes on Virgil van Dijk and Gareth Bale)', 'soccer', ['modric-vandijk'],
  'His trainer, Vlatko Vučetić, says that most of the work is with elastic bands, in small parts through the day. He does not name the exercises, so Heat has no plan.',
  ['The "speed of Bale" workout is by coach Karl Halabi. It is not the routine of Bale.']),
 ('giggs', 'Ryan Giggs', 'soccer', [], 'He tells in interviews why he began yoga. The poses are not published, so Heat chose the moves of the plan.', []),
 ('haaland', 'Erling Haaland', 'soccer', [], 'One story from a coach who visited. It is not a training plan.', []),
 ('zlatan', 'Zlatan Ibrahimović', 'soccer', [], 'Two interviews. He names no exercises, so Heat chose the moves of the plan.', []),
 ('lebron', 'LeBron James', 'basketball', ['lebron-strength', 'lebron-mobility'],
  'The best sources are his trainer, Mike Mancias, in Men\'s Health and in a long interview, and reporters of ESPN.',
  ['The four-day dumbbell plan from Fox News is copied on many sites. It names no trainer.', 'Lists of "LeBron core exercises" on fitness sites: no origin was found.']),
 ('westbrook', 'Russell Westbrook', 'basketball', ['westbrook'],
  'He keeps his gym work private. The best source is a workout in the magazine STACK, from his years in Oklahoma City.',
  ['Plans with sets for five days on fitness sites: they do not agree with each other, and they name no trainer.']),
 ('curry', 'Stephen Curry', 'basketball', ['curry'],
  'Good reports by ESPN with the words of his trainers. They name the exercises, but no sets and no repetitions.',
  ['Direct ankle exercises: no source reports them. His trainers worked on the hips on purpose.']),
 ('jordan-kobe', 'Michael Jordan and Kobe Bryant', 'basketball', ['jordan-kobe'],
  'For Jordan: sample sessions by his trainer, Tim Grover. For Bryant: the Lakers staff describe his game day, but they do not name the moves.',
  ['The Kobe "666" workout: no words from him, from a trainer or from a magazine were found.', 'Exact sets for Jordan\'s morning lifts: no numbers from his trainer were found.']),
 ('giannis-durant', 'Giannis Antetokounmpo and Kevin Durant', 'basketball', ['giannis-durant'],
  'Very little is published about their exercises. Heat has no plan for them.',
  ['Weekly plans for Giannis and gym plans for Durant on fitness sites: no origin was found.']),
 ('djokovic', 'Novak Djokovic', 'tennis', ['djokovic-strength', 'djokovic-mobility'],
  'His coach and his physiotherapist speak about method and daily stretching. No full gym plan is published.',
  ['The "Djokovic workout" with 100 kettlebell swings: no source is given.', 'The yoga poses cobra and downward dog each morning: no origin was found.']),
 ('nadal', 'Rafael Nadal', 'tennis', ['nadal'],
  'Other players tell about his warm-up before a match. His team has published no gym plan.',
  ['Shoulder bands and balance work come from one fitness blog from 2013 that names no source.']),
 ('federer', 'Roger Federer', 'tennis', ['federer'],
  'The best source is an interview from 2012, in his own words. His coach, Pierre Paganini, speaks about method.',
  ['Core circuits with push-ups: he said himself that he never does push-ups.', 'Medicine ball lunges as his main exercise: on many blogs, with no origin.']),
 ('alcaraz-sinner', 'Carlos Alcaraz and Jannik Sinner', 'tennis', ['alcaraz-sinner'],
  'For Alcaraz: his own clips, described by a magazine. For Sinner: his team speaks about method. No sets are published.',
  ['The "Alcaraz complete workout" of one magazine names no trainer.']),
 ('serena-swiatek', 'Serena Williams and Iga Świątek', 'tennis', ['serena-swiatek'],
  'The only full session is a workout that Nike made for a public event with Serena Williams. The team of Świątek keeps her exercises private.',
  ['The common "Serena Williams workout" comes from one website, with no link to her trainer.']),
 ('murray', 'Andy Murray', 'tennis', ['murray'],
  'His strength coach, Matt Little, explains the method in an interview. The exact numbers come only from search results, so they are weak.',
  ['The "Wimbledon complex" with paired jumps is known only from a shop blog. That page is gone.']),
 ('bolt-lyles', 'Usain Bolt and Noah Lyles', 'sprint', ['bolt-lyles'],
  'Lyles gave his lifts and sets himself to Men\'s Health. For Bolt there are interviews and a list of the exercises in his clips, with no sets.',
  ['Bolt\'s list of core exercises, 3 times 10: no origin was found.', 'Gym plans for Bolt on fitness sites: the numbers do not agree.']),
 ('brady', 'Tom Brady', 'American football', [], 'The plan uses the guide of his company, TB12. It is not a log of his own training.', []),
]
# Sources of older plans that are not in a research file: who says it, what it gives.
X = {
 'coachweb.com/exercises/sport-workouts/1894': ('giggs', 'Coach, interview with Ryan Giggs', 'direct', ['He took up yoga after hamstring injuries. The interview is about his fitness DVD.']),
 'rsng.com/stories/ryan-giggs': ('giggs', 'RSNG, words of Ryan Giggs', 'direct', ['He tore his hamstrings at 29 and took up yoga. He says that it helped him to play until 40 and to know his body.']),
 'soccer-training-info.com': ('giggs', 'Soccer Training Info, about his yoga video', 'reported', ['The video has five parts and takes about 40 minutes.']),
 'haaland-modern-ibrahimovic': ('haaland', 'Goal, 2020, words of coach Stanislav Macek', 'reported', ['Haaland told the coach that he does 1,000 sit-ups and 300 press-ups each day at home.']),
 'blogs.bmj.com': ('zlatan', 'British Journal of Sports Medicine blog, 2013, interview', 'direct', ['He finds the warm-up boring, but he says that it matters more with age.']),
 'fitbook.de': ('zlatan', 'Fitbook, 2023 (in German)', 'reported', ['About his training and his flexibility.']),
 'cdn.shopify.com': ('brady', 'TB12, Strength and Conditioning Guide 2022', 'reported', ['Band exercises, 20 seconds for each exercise, 3 rounds.']),
}
WEAK = ['(weak)', 'no source', 'retailer', 'estimated', 'fan page', 'man of many', "man's world"]
# Interviews with the athlete or with their own coach or staff, where the research file says only "reported".
FIRST = ['FourFourTwo, Mick Clegg', 'Tony Strudwick', 'SportsJOE 2017 interview with Ronaldo', 'Liverpool FC, interview with Salah', 'Lance!, interview with Ricardo Rosa', 'Tonal blog', 'with Mike Mancias',
         'Yahoo, interview with trainer Tim Grover', 'tennisnet, Gritsch interview', 'Aspetar journal interview', 'interview with coach', 'Forum Trenera', 'Tennis Majors interview with Ryszczuk', 'interview with Serena',
         "Men's Fitness UK interview with Bolt", 'Bolt interview', 'Track & Field News interview', 'Curry interview', 'Paganini interview']
GONE = ['fitshop.co.uk']
NAMES = {'headline only': 'Fadeaway World, headline only', 'Tim Grover interview': 'Yahoo, interview with trainer Tim Grover', 'Panichi course page': 'CoachTube, course page of coach Marco Panichi',
         'Alberto Lledo interview': 'Punto de Break, interview with coach Alberto Lledo', 'Sinner at Technogym Village': 'OA Sport, Sinner at Technogym Village', 'fan page quote, no citation': 'Fan page, a quote with no source',
         'Marco Panichi interview, 2020': 'Sport Senators, interview with coach Marco Panichi, 2020', 'Physio Milan Amanovic via Tenniscircus (2015)': 'Punto de Break, words of physio Milan Amanovic, 2015',
         'Osteopath Claudio Zimaglia interview': 'Ubitennis, interview with osteopath Claudio Zimaglia', 'Durant posts on X': 'Yardbarker, posts of Durant on X', 'Jim White, Daily Telegraph 2013 (copy)': 'Daily Telegraph 2013, Jim White (copy)'}
FIX = {'Ronaldo was never lifted heavy;': 'Ronaldo never lifted very heavy;'}

def dose(e):
    s, r, t = e.get('sets'), e.get('reps'), e.get('seconds')
    if isinstance(t, str): t = t if not t.isdigit() else int(t)
    t = None if not t else (t if 's' in t or 'min' in t else t + ' s') if isinstance(t, str) else f'{t // 60} min' if t >= 120 and t % 60 == 0 else f'{t} s'
    d = f'{s} × {r or t}' if s and (r or t) else f'{s} sets' if s else f'{r} repetitions' if r else t
    return e['name'] + (f': {d}' if d else '')

plans = {}
C = os.path.join(R, 'Packages/HeatCore/Sources/HeatCore/')
for f in ('PlanCatalogAthletes.swift', 'PlanCatalog.swift'):
    t = open(C + f).read()
    for m in re.finditer(r'Plan\(id: "([^"]+)", name: "[^"]*", kind: \.athlete(.*?)sources: \[(.*?)\]', t, re.S):
        plans[m.group(1)] = re.findall(r'"(https?://[^"]+)"', m.group(3))
OWNER = {'lewandowski-hang': 'salah-lewandowski', 'salah-balance': 'salah-lewandowski', 'jordan-grover': 'jordan-kobe', 'kobe-gameday': 'jordan-kobe', 'alcaraz': 'alcaraz-sinner',
         'serena-nike': 'serena-swiatek', 'lyles': 'bolt-lyles', 'bolt': 'bolt-lyles', 'tb12-bands': 'brady'}
out = []
for id, name, sport, files, known, claims in A:
    src = {}
    for f in files:
        d = json.load(open(f'{H}/{f}.json'))
        for s in d['sources']:
            src.setdefault(s['url'], {'url': s['url'], 'who': s['who'], 'opened': bool(s.get('opened')), 'kinds': [], 'facts': [], 'sessions': []})
        for x in d['facts']:
            t = x['text']
            for a, b in FIX.items(): t = t.replace(a, b)
            if t not in src[x['source']]['facts']: src[x['source']]['facts'].append(t)
        for s in d['sessions']:
            src[s['source']]['kinds'].append(s['strength'])
            src[s['source']]['sessions'].append({'name': s['name'], 'kind': s['strength'], 'exercises': [dose(e) for e in s['exercises']]})
    for k, (o, who, kind, facts) in X.items():
        if o == id:
            u = next(u for p in plans.values() for u in p if k in u)
            src[u] = {'url': u, 'who': who, 'opened': True, 'kinds': [kind], 'facts': facts, 'sessions': []}
    mine = [p for p in plans if OWNER.get(p, p.split('-')[0]) == id]
    wanted = {u for p in mine for u in plans[p]}
    missing = wanted - set(src)
    if missing: raise SystemExit(f'{id}: a plan uses a source that is not here: {missing}')
    rows = []
    for s in src.values():
        if not (s['facts'] or s['sessions'] or s['url'] in wanted): continue
        k = s.pop('kinds')
        s['kind'] = 'weak' if any(w in s['who'].lower() for w in WEAK) or (k and set(k) == {'weak'}) else 'direct' if 'direct' in k else 'reported'
        s['who'] = re.sub(r'\s*\((weak|from search result only|search snippet only)\)', '', s['who'])
        s['who'] = NAMES.get(s['who'], s['who']); s['who'] = s['who'][0].upper() + s['who'][1:]
        if s['kind'] == 'reported' and any(x.lower() in s['who'].lower() for x in FIRST) and 'BroBible' not in s['who']: s['kind'] = 'direct'
        s['gone'] = any(g in s['url'] for g in GONE)
        rows.append(s)
    rows.sort(key=lambda s: ({'direct': 0, 'reported': 1, 'weak': 2}[s['kind']], not s['opened']))
    out.append({'id': id, 'name': name, 'sport': sport, 'known': known, 'claims': claims, 'plans': mine, 'sources': rows})
left = set(plans) - {p for a in out for p in a['plans']}
if left: raise SystemExit(f'plans with no athlete: {left}')
json.dump(out, open(os.path.join(R, 'iOS/Heat/athlete-sources.json'), 'w'), ensure_ascii=False, indent=1)
print(len(out), 'athlete pages,', sum(len(a['sources']) for a in out), 'sources,', len(plans), 'plans')
