-- Existing palette entries keep their colour. Only a physical cartridge fills a socket.
ALTER TABLE trainer_backend.workshop_palette ADD COLUMN loaded boolean NOT NULL DEFAULT false;
