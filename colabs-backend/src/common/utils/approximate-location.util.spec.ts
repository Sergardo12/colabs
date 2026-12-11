import { offsetLocation } from './approximate-location.util';

const distanceMeters = (
  lat1: number,
  lng1: number,
  lat2: number,
  lng2: number,
) => {
  const R = 6371000;
  const dLat = ((lat2 - lat1) * Math.PI) / 180;
  const dLng = ((lng2 - lng1) * Math.PI) / 180;
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos((lat1 * Math.PI) / 180) *
      Math.cos((lat2 * Math.PI) / 180) *
      Math.sin(dLng / 2) ** 2;
  return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
};

describe('offsetLocation', () => {
  it('desplaza el punto entre 150 y 400 metros', () => {
    for (let i = 0; i < 500; i++) {
      const p = offsetLocation(-12.046, -77.042);
      const d = distanceMeters(-12.046, -77.042, p.lat, p.lng);
      expect(d).toBeGreaterThanOrEqual(148);
      expect(d).toBeLessThanOrEqual(402);
    }
  });

  it('no devuelve siempre el mismo punto', () => {
    const points = new Set(
      Array.from({ length: 20 }, () => {
        const p = offsetLocation(-12.046, -77.042);
        return `${p.lat},${p.lng}`;
      }),
    );
    expect(points.size).toBeGreaterThan(1);
  });
});