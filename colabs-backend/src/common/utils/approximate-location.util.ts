import { randomInt } from 'crypto';

const METERS_PER_DEGREE_LAT = 111_320;

// Desplaza un punto entre minMeters y maxMeters en una dirección aleatoria.
export function offsetLocation(
  lat: number,
  lng: number,
  minMeters = 150,
  maxMeters = 400,
): { lat: number; lng: number } {
  const angle = (randomInt(0, 360_000) / 1000) * (Math.PI / 180);
  const distance =
    minMeters + (randomInt(0, 1_000_001) / 1_000_000) * (maxMeters - minMeters);

  const dLat = (distance * Math.cos(angle)) / METERS_PER_DEGREE_LAT;
  const dLng =
    (distance * Math.sin(angle)) /
    (METERS_PER_DEGREE_LAT * Math.cos((lat * Math.PI) / 180));

  return {
    lat: Math.max(-90, Math.min(90, lat + dLat)),
    lng: lng + dLng,
  };
}