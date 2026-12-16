// Sample data for the home screen. Replace with API data from the backend later.

export type Category = { id: string; label: string; emoji: string };

export type Product = {
  id: string;
  name: string;
  emoji: string;
  tint: string;
  price: number;
  unit: string;
  farm: string;
  distanceKm: number;
};

export type Farmer = {
  id: string;
  name: string;
  province: string;
  rating: number;
  specialty: string;
  emoji: string;
};

export const categories: Category[] = [
  { id: 'all', label: 'All', emoji: '🧺' },
  { id: 'vegetables', label: 'Vegetables', emoji: '🥬' },
  { id: 'fruits', label: 'Fruits', emoji: '🥭' },
  { id: 'rice', label: 'Rice', emoji: '🌾' },
  { id: 'herbs', label: 'Herbs', emoji: '🌿' },
  { id: 'roots', label: 'Roots', emoji: '🥔' },
];

export const freshProducts: (Product & { category: string })[] = [
  { id: 'p1', name: 'Sweet mango', emoji: '🥭', tint: '#FFF1CC', price: 1.5, unit: 'kg', farm: 'Sokha Farm', distanceKm: 3.2, category: 'fruits' },
  { id: 'p2', name: 'Bok choy', emoji: '🥬', tint: '#E3F3DC', price: 0.8, unit: 'bunch', farm: 'Green Valley', distanceKm: 5.1, category: 'vegetables' },
  { id: 'p3', name: 'Jasmine rice', emoji: '🌾', tint: '#F6EBCF', price: 1.2, unit: 'kg', farm: 'Battambang Co-op', distanceKm: 12.4, category: 'rice' },
  { id: 'p4', name: 'Red chili', emoji: '🌶️', tint: '#FDE2DC', price: 0.5, unit: '100 g', farm: 'Dara Garden', distanceKm: 2.6, category: 'vegetables' },
  { id: 'p5', name: 'Lemongrass', emoji: '🌿', tint: '#E6F2D9', price: 0.3, unit: 'bunch', farm: 'Sokha Farm', distanceKm: 3.2, category: 'herbs' },
  { id: 'p6', name: 'Sweet potato', emoji: '🍠', tint: '#F7E1D3', price: 0.9, unit: 'kg', farm: 'Kampot Fields', distanceKm: 8.0, category: 'roots' },
];

export const farmers: Farmer[] = [
  { id: 'f1', name: 'Sokha Farm', province: 'Kandal', rating: 4.9, specialty: 'Mangoes & herbs', emoji: '👩‍🌾' },
  { id: 'f2', name: 'Battambang Co-op', province: 'Battambang', rating: 4.8, specialty: 'Jasmine rice', emoji: '👨‍🌾' },
  { id: 'f3', name: 'Green Valley', province: 'Kampong Speu', rating: 4.7, specialty: 'Leafy greens', emoji: '🧑‍🌾' },
];
