/// Indian food table. Values are typical for one household serving, rounded.
/// Based on Indian Food Composition Tables 2017 style values. Home recipes vary, mostly with oil.
///
/// name | also called | measure | grams | kcal | protein | carbs | fat | fibre | iron mg | calcium mg |
/// diet (v vegan, d dairy, e egg, m meat or fish) | price 1-3 | slots (b l d s) | flags (n Navratri, j Jain) | region (A all, N, S, E, W) | role
/// role: G grain, P protein, V vegetable, B breakfast dish, S snack, R fruit, D drink, F fat or nut
const _table = '''
Roti|Chapati, phulka|1 medium|40|110|3.5|21|1.5|3|1.6|14|v|1|l d|j|A|G
Multigrain roti||1 medium|45|125|4.5|22|2|4|2|30|v|1|l d|j|A|G
Bajra roti|Pearl millet|1 medium|50|150|4.5|27|2.5|4.5|3|18|v|1|l d|j|W|G
Jowar roti|Sorghum, bhakri|1 medium|50|145|4|30|1|4.5|1.8|12|v|1|l d|j|W|G
Ragi roti|Finger millet|1 medium|50|140|3|29|1.3|5|2|150|v|1|l d|j|S|G
Makki roti|Maize|1 medium|60|175|4|34|2.5|4|1.4|8|v|1|l d|j|N|G
Plain paratha||1 medium|60|200|4.5|27|8.5|4|2|18|v|1|b l|j|N|G
White rice|Chawal|1 katori cooked|150|195|4|43|0.4|0.6|0.4|10|v|1|l d|j|A|G
Brown rice||1 katori cooked|150|170|3.8|35|1.4|2.7|0.8|12|v|2|l d|j|A|G
Jeera rice||1 katori|150|225|4|42|4.5|0.8|0.7|15|v|1|l d|j|N|G
Millet khichdi|Foxtail, bajra|1 katori|200|230|8|38|5|5|2.5|35|v|1|l d||A|G
Moong dal khichdi||1 katori|200|220|8.5|37|4.5|3.5|1.8|30|v|1|l d|j|A|G
Curd rice|Thayir sadam|1 katori|200|215|6|34|6|1|0.5|120|d|1|l d|j|S|G
Lemon rice||1 katori|150|240|4.5|40|7|1.5|1|18|v|1|b l|j|S|G
Veg pulao||1 katori|160|235|5|39|6.5|2.5|1|28|v|1|l d||A|G
Chicken biryani||1 plate|300|480|26|55|17|2.5|2.4|55|m|2|l d||A|G
Sama rice|Vrat ke chawal|1 katori cooked|150|175|3.5|37|1.2|3|1.4|10|v|2|l d|n j|A|G
Kuttu roti|Buckwheat|1 medium|50|155|4.5|29|2.5|3.5|2.4|12|v|2|l d|n j|N|G
Singhara roti|Water chestnut|1 medium|50|160|2.5|34|1.8|3|1.3|14|v|2|l d|n j|N|G
Rajgira roti|Amaranth|1 medium|50|165|5|29|3.4|3.5|3.6|78|v|2|l d|n j|W|G
Toor dal|Arhar, varan|1 katori|180|165|9.5|24|3.8|5|1.9|38|v|1|l d|j|A|P
Moong dal||1 katori|180|155|10|22|3.2|4.5|2|32|v|1|l d|j|A|P
Masoor dal||1 katori|180|160|10.5|23|3.2|5|3|28|v|1|l d|j|A|P
Dal makhani||1 katori|180|265|11|27|12.5|7|3|85|d|2|l d||N|P
Chana dal||1 katori|180|190|10.5|27|4.8|7|2.4|40|v|1|l d|j|A|P
Rajma|Kidney beans|1 katori|180|210|11|31|4.8|9|3.6|70|v|1|l d||N|P
Chole|Chickpea curry|1 katori|180|240|11|33|7|9.5|3.8|75|v|1|l d||N|P
Lobia|Black-eyed peas|1 katori|180|195|11|29|4|8|3.4|48|v|1|l d||A|P
Sprouted moong|Sprouts salad|1 katori|120|120|9|19|0.8|5.5|1.8|35|v|1|b s|j|A|P
Sambar||1 katori|200|140|6.5|21|3.5|5|2|55|v|1|b l d||S|P
Kadhi||1 katori|200|170|6.5|17|8.5|1.5|1|150|d|1|l d|j|N|P
Soya chunk curry|Meal maker|1 katori|180|215|21|15|7.8|6|8|140|v|1|l d||A|P
Paneer bhurji||1 katori|130|290|17|7|21.5|1.5|0.8|420|d|2|b l d||N|P
Palak paneer||1 katori|180|270|14|10|19.5|4|3|430|d|2|l d||N|P
Paneer tikka||6 pieces|150|300|20|9|20.5|1.5|0.9|460|d|3|l d s||N|P
Paneer, plain|Raw paneer|1 slab, 100 g|100|290|19|4|22|0|0.4|480|d|2|b l d s|n j|A|P
Low-fat paneer||1 slab, 100 g|100|195|24|6|8|0|0.4|520|d|2|b l d s|n j|A|P
Tofu bhurji||1 katori|150|200|16|7|12.5|2.5|3|260|v|2|b l d||A|P
Boiled eggs|Anda|2 eggs|100|150|12.6|1.1|10.5|0|1.8|50|e|1|b l s||A|P
Egg whites||4 whites|132|68|14.4|1|0.3|0|0.1|9|e|1|b s||A|P
Egg bhurji||2 eggs|130|215|13.5|4|16|0.8|2.1|65|e|1|b l d||A|P
Egg curry||2 eggs, 1 katori|200|265|15|9|18.5|2|2.6|80|e|1|l d||A|P
Chicken curry||1 katori|180|270|26|7|15|1.5|1.8|45|m|2|l d||A|P
Tandoori chicken||2 pieces|160|265|34|4|12.5|0.5|1.6|40|m|3|l d||N|P
Grilled chicken breast||1 piece|120|195|36|0|5|0|1.1|15|m|2|l d||A|P
Fish curry|Rohu, surmai|1 katori|180|230|24|6|12|1|1.6|90|m|2|l d||E|P
Grilled fish||1 piece|130|185|27|1|8|0|0.8|45|m|3|l d||A|P
Prawn masala||1 katori|150|190|22|6|8.5|1|2.6|120|m|3|l d||S|P
Mutton curry||1 katori|180|330|27|6|22|1.2|3.4|40|m|3|l d||A|P
Keema||1 katori|150|300|25|6|19.5|1.5|3|40|m|3|l d||N|P
Aloo sabzi|Potato|1 katori|150|165|3|25|6|3|1|18|v|1|b l d||A|V
Vrat aloo|Potato with rock salt|1 katori|150|170|2.8|26|6|3|0.9|15|v|1|l d|n|A|V
Bhindi|Okra|1 katori|130|125|2.8|11|7.8|4.5|1|95|v|1|l d|j|A|V
Baingan bharta|Aubergine|1 katori|150|120|2.6|13|6.5|5|0.8|30|v|1|l d||N|V
Gobi matar|Cauliflower and peas|1 katori|150|135|5|15|6.5|5|1.5|40|v|1|l d||N|V
Lauki|Bottle gourd|1 katori|150|85|1.5|8|5.2|2.5|0.6|35|v|1|l d|n j|A|V
Palak sabzi|Spinach|1 katori|150|105|4|8|6.5|4.5|4|140|v|1|l d|j|A|V
Beans poriyal|French beans with coconut|1 katori|130|115|3|11|6.8|5|1.2|60|v|1|l d|j|S|V
Cabbage thoran||1 katori|130|105|2.6|10|6.2|4.5|0.9|65|v|1|l d|j|S|V
Mixed veg sabzi||1 katori|150|140|4|16|7|5|1.4|50|v|1|l d||A|V
Sarson ka saag|Mustard greens|1 katori|180|155|5.5|12|9.8|6|3.6|230|d|1|l d||N|V
Kachumber|Cucumber, tomato, onion|1 katori|120|35|1.4|7|0.3|2|0.5|25|v|1|l d||A|V
Cucumber salad|Kheera|1 katori|120|20|0.8|4|0.1|1|0.3|20|v|1|l d s|n j|A|V
Pumpkin sabzi|Kaddu|1 katori|150|110|2|14|5.5|3|0.8|32|v|1|l d|n j|A|V
Poha|Flattened rice|1 plate|180|270|5.5|45|7.8|3|4|25|v|1|b s||W|B
Upma|Rava|1 plate|200|250|6.5|38|8|3|1.5|25|v|1|b||S|B
Idli|Steamed rice cake|3 pieces|150|195|6|40|0.9|2.5|1|25|v|1|b|j|S|B
Plain dosa||1 large|100|190|4.5|32|5|1.8|1|18|v|1|b d|j|S|B
Masala dosa||1 large|180|320|7|49|10.8|4|1.8|35|v|1|b d||S|B
Ragi dosa||2 medium|120|210|5.5|37|4.5|5|2.6|210|v|1|b d|j|S|B
Pesarattu|Moong dosa|2 medium|140|230|12|33|5.6|6|2.6|40|v|1|b d||S|B
Moong chilla||2 medium|140|225|13|28|6.5|5.5|2.6|45|v|1|b s||N|B
Besan chilla|Gram flour|2 medium|140|240|11|27|9.5|5.5|2.8|40|v|1|b s||N|B
Paneer paratha||1 medium|110|310|11.5|34|14|4.5|2.2|210|d|2|b||N|B
Aloo paratha||1 medium|120|290|6.5|43|10|5|2.4|30|v|1|b||N|B
Oats with milk||1 bowl|250|255|11|37|7|4.5|2|260|d|1|b|j|A|B
Vegetable daliya|Broken wheat|1 bowl|220|215|7|37|4.5|7|2|35|v|1|b d||N|B
Muesli and curd||1 bowl|230|310|12|46|8.8|5.5|2.6|270|d|3|b||A|B
Egg sandwich||1 sandwich|150|310|16|31|13|3.5|2.6|95|e|1|b s||A|B
Puttu and kadala||1 plate|250|360|12|59|8.5|10|3.6|55|v|1|b||S|B
Thepla||2 pieces|80|240|6|32|9.8|4.5|2.6|55|d|1|b s||W|B
Dhokla||4 pieces|140|215|9|31|6|3.5|1.8|50|v|1|b s|j|W|B
Sabudana khichdi|Tapioca|1 katori|160|330|5|52|11.5|1.5|1.2|25|v|1|b s|n|W|B
Kuttu chilla|Buckwheat|2 medium|130|235|7.5|36|7|5|3.2|20|v|2|b s|n j|N|B
Curd|Dahi|1 katori|150|95|5|7|5.2|0|0.2|180|d|1|b l d s|n j|A|P
Greek yogurt|Hung curd|1 katori|150|135|14|7|5.6|0|0.2|190|d|3|b s|n j|A|P
Milk|Toned|1 glass|250|145|8|12.5|7.5|0|0.2|300|d|1|b s|n j|A|D
Chaas|Buttermilk|1 glass|250|45|2.5|4|2|0|0.1|100|d|1|l s|n j|A|D
Lassi, sweet||1 glass|250|190|6|28|6|0|0.2|210|d|1|s|n j|N|D
Whey in water||1 scoop|30|120|24|3|1.5|0|0.3|130|d|3|b s|n j|A|D
Sattu drink|Roasted gram|1 glass, 40 g sattu|290|155|9|24|2.4|6.5|3.4|25|v|1|b s|j|E|D
Coconut water|Nariyal pani|1 glass|250|48|1.8|9.3|0.5|2.5|0.7|60|v|2|s|n j|S|D
Nimbu pani|Salt and sugar|1 glass|250|62|0.1|15.5|0|0.1|0.1|8|v|1|s|n j|A|D
Masala chai|With milk and sugar|1 cup|150|75|2|10.5|2.7|0|0.1|75|d|1|b s|j|A|D
Banana|Kela|1 medium|110|105|1.3|25|0.3|3|0.3|6|v|1|b s|n|A|R
Apple|Seb|1 medium|170|92|0.4|22|0.3|4|0.2|10|v|2|b s|n j|N|R
Papaya||1 katori|150|62|0.7|14.5|0.3|2.6|0.4|30|v|1|b s|n j|A|R
Guava|Amrud|1 medium|120|80|3|15.5|1|6.5|0.3|22|v|1|s|n j|A|R
Mango|Aam|1 katori|150|92|1.2|21|0.5|2.4|0.3|17|v|2|b s|n j|A|R
Orange|Santra|1 medium|140|64|1.3|14.5|0.2|3.3|0.2|55|v|1|s|n j|A|R
Pomegranate|Anar|1 katori|120|100|2|21|1|4.8|0.4|12|v|3|s|n j|W|R
Dates|Khajoor|4 pieces|32|90|0.8|22|0.1|2.5|0.4|15|v|2|b s|n j|A|R
Roasted chana||1 handful|30|110|6.5|17|1.7|5|1.6|18|v|1|s|j|A|S
Peanuts|Moongphali|1 handful|30|170|7.8|5|13.6|2.5|0.8|20|v|1|s|n|A|F
Almonds|Badam|10 pieces|12|72|2.5|2.4|6|1.5|0.5|32|v|3|b s|n j|A|F
Walnuts|Akhrot|4 halves|14|92|2.1|1.9|9.1|1|0.4|14|v|3|s|n j|N|F
Roasted makhana|Fox nuts|1 katori|25|105|2.5|18|2.6|2|0.4|15|v|2|s|n j|E|S
Sprouts chaat||1 katori|150|145|8.5|23|2.2|6|2.2|42|v|1|s||A|S
Peanut chikki||1 piece|30|150|4|16|8|1.5|0.8|18|v|1|s|n|W|S
Til laddoo|Sesame|1 piece|25|120|2.5|13|6.4|1.5|1.6|140|v|1|s|n j|A|S
Besan laddoo||1 piece|40|185|3.5|21|9.6|1.5|1|15|d|2|s|j|N|S
Vegetable sandwich||1 sandwich|140|240|7|37|7|4|2|70|d|1|b s||A|S
Samosa||1 piece|90|260|4.5|30|13.5|2.5|1.4|20|v|1|s||N|S
Protein bar||1 bar|60|220|20|22|7|4|1.6|120|d|3|s||A|S
Peanut butter||1 tablespoon|16|95|3.8|3.2|8|1|0.3|8|v|2|b s||A|F
Ghee||1 teaspoon|5|45|0|0|5|0|0|0|d|2|b l d|n j|A|F
Garden cress laddoo|Halim, aliv|1 piece|25|105|2.4|14|4.4|1.5|8|40|d|1|s|j|W|S
''';

class Food {
  final String id, name, alt, measure, diet, region, role;
  final double grams, kcal, protein, carbs, fat, fibre, iron, calcium;
  final int price;
  final Set<String> slots, flags;
  const Food._(this.id, this.name, this.alt, this.measure, this.grams, this.kcal, this.protein, this.carbs, this.fat, this.fibre, this.iron,
      this.calcium, this.diet, this.price, this.slots, this.flags, this.region, this.role);

  factory Food.row(String row) {
    final c = row.split('|');
    double n(int i) => double.parse(c[i]);
    return Food._(c[0].toLowerCase().replaceAll(RegExp('[^a-z]+'), '_'), c[0], c[1], c[2], n(3), n(4), n(5), n(6), n(7), n(8), n(9), n(10), c[11],
        int.parse(c[12]), c[13].split(' ').toSet(), c[14].split(' ').where((s) => s.isNotEmpty).toSet(), c[15], c[16]);
  }

  bool matches(String q) => name.toLowerCase().contains(q) || alt.toLowerCase().contains(q);
}

final List<Food> foods = _table.trim().split('\n').map(Food.row).toList();
final foodById = {for (final f in foods) f.id: f};

class Recipe {
  final String id, name, foodId, time;
  final List<String> need, steps;

  /// (goal, change)
  final List<(String, String)> variants;
  const Recipe(this.id, this.name, this.foodId, this.time, this.need, this.steps, this.variants);
}

const recipes = <Recipe>[
  Recipe('moong_chilla', 'Moong chilla', 'moong_chilla', '20 min', ['1 katori moong dal, soaked 4 hours', '1 green chilli, ginger', '2 tsp oil', 'Salt, jeera'],
      ['Grind the dal with chilli, ginger and a little water', 'Rest 10 minutes', 'Spread thin on a hot pan', 'Cook 2 minutes a side'], [('More protein', 'Fill with 50 g crumbled paneer'), ('Fat loss', 'Use a non-stick pan and 1 tsp oil'), ('Before a hard session', 'Add a banana on the side')]),
  Recipe('soya', 'Soya chunk curry', 'soya_chunk_curry', '25 min', ['40 g dry soya chunks', '1 onion, 1 tomato', 'Ginger-garlic, garam masala', '2 tsp oil'],
      ['Boil the chunks 5 minutes, squeeze out the water', 'Brown the onion, add tomato and spices', 'Add chunks and 1 cup water', 'Simmer 10 minutes'], [('More protein', 'Use 60 g chunks'), ('More carbs', 'Serve with 1.5 katori rice'), ('Jain', 'Skip onion, garlic and ginger, use curd')]),
  Recipe('khichdi', 'Recovery khichdi', 'moong_dal_khichdi', '25 min', ['Half katori rice', 'Half katori moong dal', 'Turmeric, jeera', '1 tsp ghee'],
      ['Rinse rice and dal together', 'Temper jeera in ghee', 'Add everything with 4 cups water', 'Pressure cook 3 whistles'], [('More protein', 'Use 2 parts dal to 1 part rice, add curd'), ('Upset stomach', 'Cook it thinner, skip spices'), ('Fat loss', 'Add a katori of lauki')]),
  Recipe('paneer_bhurji', 'Paneer bhurji', 'paneer_bhurji', '12 min', ['100 g paneer', '1 onion, 1 tomato, capsicum', '1 tsp oil', 'Turmeric, chilli'],
      ['Soften the onion in oil', 'Add tomato, capsicum and spices', 'Crumble in the paneer', 'Cook 3 minutes'], [('Fat loss', 'Use low-fat paneer'), ('Vegan', 'Swap in tofu'), ('Navratri', 'No onion, use tomato and rock salt')]),
  Recipe('sattu', 'Sattu cooler', 'sattu_drink', '3 min', ['40 g sattu', '1 glass cold water', 'Lemon, roasted jeera, salt'],
      ['Whisk sattu into a little water until smooth', 'Add the rest of the water', 'Season and drink'], [('Before training', 'Add 2 tsp jaggery'), ('More protein', 'Make it with milk')]),
  Recipe('chicken_curry', 'Lean chicken curry', 'chicken_curry', '35 min', ['200 g chicken breast or thigh', '1 onion, 2 tomatoes', '3 tbsp curd', '2 tsp oil, spices'],
      ['Marinate chicken in curd and spices', 'Brown the onion, add tomato', 'Add chicken, cover', 'Simmer 20 minutes'], [('Fat loss', 'Use breast, 1 tsp oil'), ('Muscle gain', 'Use thigh, serve with extra rice')]),
  Recipe('ragi_dosa', 'Instant ragi dosa', 'ragi_dosa', '15 min', ['1 katori ragi flour', 'Quarter katori rice flour', 'Half katori curd', 'Water, salt'],
      ['Whisk to a thin batter', 'Rest 10 minutes', 'Pour thin on a hot pan', 'Cook until the edges lift'], [('More protein', 'Mix in 2 tbsp besan'), ('Vegan', 'Use water and lemon instead of curd')]),
  Recipe('poha', 'Peanut poha', 'poha', '12 min', ['1.5 katori thick poha', '1 onion, peas', '1 tbsp peanuts', '2 tsp oil, turmeric, lemon'],
      ['Rinse poha and drain', 'Roast peanuts, soften onion', 'Add turmeric, peas and poha', 'Steam 2 minutes, add lemon'], [('More protein', 'Add sprouts or 2 eggs'), ('Before a run', 'Skip the peanuts')]),
  Recipe('curd_bowl', 'High-protein curd bowl', 'greek_yogurt', '3 min', ['1 katori hung curd', '1 fruit', '10 almonds'],
      ['Whisk the curd', 'Slice fruit on top', 'Add almonds'], [('More protein', 'Stir in half a scoop of whey'), ('Fat loss', 'Skip the nuts')]),
  Recipe('rajma', 'Rajma chawal', 'rajma', '45 min', ['1 katori rajma, soaked overnight', '1 onion, 2 tomatoes', 'Ginger-garlic', '2 tsp oil'],
      ['Pressure cook rajma until soft', 'Cook onion, tomato and spices', 'Combine and simmer 15 minutes', 'Serve with rice'], [('Fat loss', 'More rajma, half the rice'), ('Match day', 'More rice, half the rajma')]),
  Recipe('vrat_plate', 'Navratri athlete plate', 'sama_rice', '25 min', ['1 katori sama rice', '100 g paneer', '1 katori curd', 'Rock salt, jeera, ghee'],
      ['Temper jeera in ghee', 'Add sama rice and 2.5 cups water, cook 12 minutes', 'Sear the paneer', 'Serve with curd'], [('Hard training day', 'Add vrat aloo'), ('Fat loss', 'Use low-fat paneer')]),
  Recipe('egg_bhurji', 'Egg bhurji roti', 'egg_bhurji', '10 min', ['2 eggs', '1 onion, 1 tomato', '1 tsp oil', '2 roti'],
      ['Soften onion and tomato', 'Pour in beaten eggs', 'Stir until just set', 'Serve with roti'], [('More protein', 'Add 3 egg whites'), ('More carbs', 'Add a third roti')]),
];
