-- Wanted board: members ask the guild for items the bank does not have,
-- others take over a share ("I farm this") and mark it as handed in.
CREATE TABLE guild_wanted (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 guild_id BIGINT UNSIGNED NOT NULL,
 user_id BIGINT UNSIGNED NOT NULL,
 wow_item_id INT UNSIGNED NULL,
 name VARCHAR(120) NOT NULL,
 quantity INT UNSIGNED NOT NULL,
 note VARCHAR(200) NOT NULL DEFAULT '',
 for_bank TINYINT UNSIGNED NOT NULL DEFAULT 0,
 status ENUM('open','done','cancelled','expired') NOT NULL DEFAULT 'open',
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 expires_at DATETIME NOT NULL,
 closed_at DATETIME NULL,
 KEY ix_wanted_open (guild_id,status,id),
 KEY ix_wanted_user (guild_id,user_id,status),
 FOREIGN KEY (guild_id) REFERENCES guilds(id),
 FOREIGN KEY (user_id) REFERENCES users(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE guild_wanted_claims (
 wanted_id BIGINT UNSIGNED NOT NULL,
 user_id BIGINT UNSIGNED NOT NULL,
 quantity INT UNSIGNED NOT NULL,
 delivered_qty INT UNSIGNED NOT NULL DEFAULT 0,
 updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 PRIMARY KEY (wanted_id,user_id),
 FOREIGN KEY (wanted_id) REFERENCES guild_wanted(id) ON DELETE CASCADE,
 FOREIGN KEY (user_id) REFERENCES users(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- Every in-game action counts once, however often the same file is uploaded.
CREATE TABLE guild_wanted_actions (
 guild_id BIGINT UNSIGNED NOT NULL,
 user_id BIGINT UNSIGNED NOT NULL,
 client_key VARCHAR(40) NOT NULL,
 error VARCHAR(40) NOT NULL DEFAULT '',
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 PRIMARY KEY (guild_id,user_id,client_key),
 FOREIGN KEY (guild_id) REFERENCES guilds(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
ALTER TABLE notifications
 MODIFY kind ENUM('order.submitted','order.decided','order.fulfilled','order.cancelled','wanted.claimed','wanted.delivered','wanted.done') NOT NULL,
 MODIFY order_id BIGINT UNSIGNED NULL,
 ADD COLUMN wanted_id BIGINT UNSIGNED NULL AFTER order_id,
 ADD FOREIGN KEY (wanted_id) REFERENCES guild_wanted(id) ON DELETE CASCADE;
INSERT IGNORE INTO schema_migrations (name) VALUES ('023_wanted.sql');
