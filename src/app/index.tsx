import { Image } from 'expo-image';
import { SymbolView } from 'expo-symbols';
import { useMemo, useState } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, TextInput, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { Brand } from '@/constants/brand';
import { BottomTabInset } from '@/constants/theme';
import { categories, farmers, freshProducts, type Farmer, type Product } from '@/data/home';

const H_PAD = 20;

export default function HomeScreen() {
  const insets = useSafeAreaInsets();
  const [category, setCategory] = useState('all');
  const [query, setQuery] = useState('');

  const products = useMemo(() => {
    const q = query.trim().toLowerCase();
    return freshProducts.filter(
      (p) =>
        (category === 'all' || p.category === category) &&
        (!q || p.name.toLowerCase().includes(q) || p.farm.toLowerCase().includes(q)),
    );
  }, [category, query]);

  return (
    <ScrollView
      style={styles.screen}
      contentInsetAdjustmentBehavior="never"
      contentContainerStyle={{
        paddingTop: 8,
        paddingBottom: insets.bottom + BottomTabInset + 24,
      }}
      keyboardShouldPersistTaps="handled"
      showsVerticalScrollIndicator={false}>
      {/* Header */}
      <View style={styles.header}>
        <Image source={require('@/assets/images/logo.png')} style={styles.headerLogo} />
        <View style={styles.headerText}>
          <Text style={styles.greeting}>Good morning 👋</Text>
          <Text style={styles.headerTitle}>What&apos;s fresh today?</Text>
        </View>
        <Pressable style={styles.iconButton} accessibilityLabel="Cart" hitSlop={8}>
          <SymbolView
            name={{ ios: 'basket', android: 'shopping_basket', web: 'shopping_basket' }}
            size={22}
            tintColor={Brand.green}
            fallback={<Text style={styles.iconFallback}>🧺</Text>}
          />
        </Pressable>
      </View>

      {/* Search */}
      <View style={styles.search}>
        <SymbolView
          name={{ ios: 'magnifyingglass', android: 'search', web: 'search' }}
          size={18}
          tintColor={Brand.textMuted}
          fallback={<Text>🔍</Text>}
        />
        <TextInput
          value={query}
          onChangeText={setQuery}
          placeholder="Search vegetables, fruits, farms…"
          placeholderTextColor={Brand.textMuted}
          style={styles.searchInput}
          returnKeyType="search"
          clearButtonMode="while-editing"
        />
      </View>

      {/* Season banner */}
      <View style={styles.banner}>
        <View style={styles.bannerText}>
          <Text style={styles.bannerEyebrow}>MANGO SEASON</Text>
          <Text style={styles.bannerTitle}>Straight from the farm, picked this morning</Text>
          <Pressable style={styles.bannerButton}>
            <Text style={styles.bannerButtonText}>Shop now</Text>
          </Pressable>
        </View>
        <Text style={styles.bannerEmoji}>🥭</Text>
      </View>

      {/* Categories */}
      <SectionHeader title="Categories" />
      <ScrollView
        horizontal
        showsHorizontalScrollIndicator={false}
        contentContainerStyle={styles.chips}>
        {categories.map((c) => {
          const active = c.id === category;
          return (
            <Pressable
              key={c.id}
              onPress={() => setCategory(c.id)}
              style={[styles.chip, active && styles.chipActive]}
              accessibilityRole="button"
              accessibilityState={{ selected: active }}>
              <Text style={styles.chipEmoji}>{c.emoji}</Text>
              <Text style={[styles.chipLabel, active && styles.chipLabelActive]}>{c.label}</Text>
            </Pressable>
          );
        })}
      </ScrollView>

      {/* Products */}
      <SectionHeader title="Fresh today" action="See all" />
      {products.length === 0 ? (
        <View style={styles.empty}>
          <Text style={styles.emptyEmoji}>🌱</Text>
          <Text style={styles.emptyText}>Nothing found. Try another search or category.</Text>
        </View>
      ) : (
        <View style={styles.grid}>
          {products.map((p) => (
            <ProductCard key={p.id} product={p} />
          ))}
        </View>
      )}

      {/* Farmers */}
      <SectionHeader title="Farmers near you" action="See all" />
      <View style={styles.farmerList}>
        {farmers.map((f) => (
          <FarmerRow key={f.id} farmer={f} />
        ))}
      </View>
    </ScrollView>
  );
}

function SectionHeader({ title, action }: { title: string; action?: string }) {
  return (
    <View style={styles.sectionHeader}>
      <Text style={styles.sectionTitle}>{title}</Text>
      {action ? (
        <Pressable hitSlop={8}>
          <Text style={styles.sectionAction}>{action}</Text>
        </Pressable>
      ) : null}
    </View>
  );
}

function ProductCard({ product }: { product: Product }) {
  return (
    <Pressable style={({ pressed }) => [styles.card, pressed && styles.pressed]}>
      <View style={[styles.cardImage, { backgroundColor: product.tint }]}>
        <Text style={styles.cardEmoji}>{product.emoji}</Text>
        <View style={styles.distance}>
          <Text style={styles.distanceText}>{product.distanceKm.toFixed(1)} km</Text>
        </View>
      </View>
      <View style={styles.cardBody}>
        <Text style={styles.cardName} numberOfLines={1}>
          {product.name}
        </Text>
        <Text style={styles.cardFarm} numberOfLines={1}>
          {product.farm}
        </Text>
        <View style={styles.cardFooter}>
          <Text style={styles.price}>
            ${product.price.toFixed(2)}
            <Text style={styles.unit}> / {product.unit}</Text>
          </Text>
          <View style={styles.addButton}>
            <Text style={styles.addText}>+</Text>
          </View>
        </View>
      </View>
    </Pressable>
  );
}

function FarmerRow({ farmer }: { farmer: Farmer }) {
  return (
    <Pressable style={({ pressed }) => [styles.farmer, pressed && styles.pressed]}>
      <View style={styles.avatar}>
        <Text style={styles.avatarEmoji}>{farmer.emoji}</Text>
      </View>
      <View style={styles.farmerInfo}>
        <Text style={styles.farmerName}>{farmer.name}</Text>
        <Text style={styles.farmerMeta}>
          {farmer.specialty} · {farmer.province}
        </Text>
      </View>
      <View style={styles.rating}>
        <Text style={styles.ratingText}>★ {farmer.rating.toFixed(1)}</Text>
      </View>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: Brand.cream },
  pressed: { opacity: 0.85, transform: [{ scale: 0.98 }] },

  header: { flexDirection: 'row', alignItems: 'center', paddingHorizontal: H_PAD, gap: 12 },
  headerLogo: { width: 48, height: 48, borderRadius: 24, backgroundColor: '#fff' },
  headerText: { flex: 1 },
  greeting: { fontSize: 14, color: Brand.textMuted },
  headerTitle: { fontSize: 22, fontWeight: '800', color: Brand.text },
  iconButton: {
    width: 44,
    height: 44,
    borderRadius: 22,
    backgroundColor: Brand.greenSoft,
    alignItems: 'center',
    justifyContent: 'center',
  },
  iconFallback: { fontSize: 20 },

  search: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
    marginHorizontal: H_PAD,
    marginTop: 18,
    paddingHorizontal: 14,
    height: 48,
    borderRadius: 14,
    backgroundColor: Brand.card,
    borderWidth: 1,
    borderColor: Brand.border,
  },
  searchInput: { flex: 1, fontSize: 16, color: Brand.text },

  banner: {
    flexDirection: 'row',
    alignItems: 'center',
    marginHorizontal: H_PAD,
    marginTop: 18,
    padding: 18,
    borderRadius: 20,
    backgroundColor: Brand.green,
    overflow: 'hidden',
  },
  bannerText: { flex: 1, gap: 6 },
  bannerEyebrow: { fontSize: 12, fontWeight: '700', letterSpacing: 1.2, color: Brand.goldSoft },
  bannerTitle: { fontSize: 18, fontWeight: '700', color: '#fff', lineHeight: 24 },
  bannerButton: {
    alignSelf: 'flex-start',
    marginTop: 6,
    backgroundColor: Brand.gold,
    paddingHorizontal: 16,
    paddingVertical: 8,
    borderRadius: 999,
  },
  bannerButtonText: { fontWeight: '700', color: '#3A2A05' },
  bannerEmoji: { fontSize: 72, marginLeft: 8 },

  sectionHeader: {
    flexDirection: 'row',
    alignItems: 'baseline',
    justifyContent: 'space-between',
    paddingHorizontal: H_PAD,
    marginTop: 26,
    marginBottom: 12,
  },
  sectionTitle: { fontSize: 19, fontWeight: '800', color: Brand.text },
  sectionAction: { fontSize: 14, fontWeight: '600', color: Brand.green },

  chips: { paddingHorizontal: H_PAD, gap: 8 },
  chip: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 6,
    paddingHorizontal: 14,
    height: 40,
    borderRadius: 999,
    backgroundColor: Brand.card,
    borderWidth: 1,
    borderColor: Brand.border,
  },
  chipActive: { backgroundColor: Brand.green, borderColor: Brand.green },
  chipEmoji: { fontSize: 16 },
  chipLabel: { fontSize: 14, fontWeight: '600', color: Brand.text },
  chipLabelActive: { color: '#fff' },

  grid: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    paddingHorizontal: H_PAD,
    justifyContent: 'space-between',
    rowGap: 14,
  },
  card: {
    width: '48%',
    borderRadius: 18,
    backgroundColor: Brand.card,
    borderWidth: 1,
    borderColor: Brand.border,
    overflow: 'hidden',
  },
  cardImage: { height: 110, alignItems: 'center', justifyContent: 'center' },
  cardEmoji: { fontSize: 54 },
  distance: {
    position: 'absolute',
    top: 8,
    left: 8,
    backgroundColor: 'rgba(255,255,255,0.9)',
    paddingHorizontal: 8,
    paddingVertical: 3,
    borderRadius: 999,
  },
  distanceText: { fontSize: 11, fontWeight: '600', color: Brand.textMuted },
  cardBody: { padding: 12, gap: 2 },
  cardName: { fontSize: 16, fontWeight: '700', color: Brand.text },
  cardFarm: { fontSize: 13, color: Brand.textMuted },
  cardFooter: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    marginTop: 8,
  },
  price: { fontSize: 16, fontWeight: '800', color: Brand.green },
  unit: { fontSize: 12, fontWeight: '500', color: Brand.textMuted },
  addButton: {
    width: 30,
    height: 30,
    borderRadius: 15,
    backgroundColor: Brand.gold,
    alignItems: 'center',
    justifyContent: 'center',
  },
  addText: { fontSize: 20, fontWeight: '700', color: '#fff', marginTop: -2 },

  empty: { alignItems: 'center', paddingVertical: 28, gap: 6 },
  emptyEmoji: { fontSize: 36 },
  emptyText: { color: Brand.textMuted, fontSize: 14 },

  farmerList: { paddingHorizontal: H_PAD, gap: 10 },
  farmer: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
    padding: 12,
    borderRadius: 16,
    backgroundColor: Brand.card,
    borderWidth: 1,
    borderColor: Brand.border,
  },
  avatar: {
    width: 48,
    height: 48,
    borderRadius: 24,
    backgroundColor: Brand.goldSoft,
    alignItems: 'center',
    justifyContent: 'center',
  },
  avatarEmoji: { fontSize: 26 },
  farmerInfo: { flex: 1 },
  farmerName: { fontSize: 16, fontWeight: '700', color: Brand.text },
  farmerMeta: { fontSize: 13, color: Brand.textMuted, marginTop: 2 },
  rating: {
    backgroundColor: Brand.greenSoft,
    paddingHorizontal: 10,
    paddingVertical: 5,
    borderRadius: 999,
  },
  ratingText: { fontSize: 13, fontWeight: '700', color: Brand.greenDark },
});
