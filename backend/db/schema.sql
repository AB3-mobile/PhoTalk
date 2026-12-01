-- 메신저와 사진 데이터의 MySQL 테이블을 만드는 파일이다.
-- This file creates the MySQL tables for messenger and photo data.

-- 이미 있는 테이블은 건너뜀, 구조 변경은 초기화 후 실행
-- 문자셋은 DB 기본값 사용, FK 컬럼의 정렬규칙이 다르면 오류 발생

-- DB 생성
CREATE DATABASE IF NOT EXISTS PhoTalk_db
  DEFAULT CHARACTER SET utf8mb4;
USE PhoTalk_db;

-- 선택: 메신저, 사진 테이블 초기화, 데이터 전부 삭제 발생
-- 자식 테이블부터 삭제해야 FK 오류 없음
-- SET FOREIGN_KEY_CHECKS = 0;
-- DROP TABLE IF EXISTS photo_face, photo_data, photo,
--   message_keyword, participant, message_block,
--   chatroom_relationship, people_photo, chatroom_people,
--   message_summarize, message_mood, known_person, chatroom;
-- SET FOREIGN_KEY_CHECKS = 1;

-- 사용자
CREATE TABLE IF NOT EXISTS `user` (
  `user_id`  CHAR(36) NOT NULL,
  CONSTRAINT `PK_USER` PRIMARY KEY (`user_id`)
) ENGINE=InnoDB;

-- 질의 기록
CREATE TABLE IF NOT EXISTS `query` (
  `query_id`       CHAR(36)       NOT NULL,
  `user_id`        CHAR(36)       NOT NULL,
  `context`        TEXT           NULL,
  `response_date`  DATETIME       NULL,
  `response_time`  DECIMAL(10, 5) NULL,
  `scope`          ENUM('local', 'global', 'other') NULL,
  `model_name`     VARCHAR(100)   NULL,
  `input_tokens`   INT            NULL,
  `output_tokens`  INT            NULL,
  `cost_usd`       DECIMAL(10, 5) NULL,
  `answer`         TEXT           NULL,
  `refer_kg`       JSON           NULL,
  CONSTRAINT `PK_QUERY` PRIMARY KEY (`query_id`),
  CONSTRAINT `FK_user_TO_query`
    FOREIGN KEY (`user_id`) REFERENCES `user` (`user_id`)
    ON DELETE CASCADE
) ENGINE=InnoDB;

-- 인덱싱한 채팅방
CREATE TABLE IF NOT EXISTS `chatroom` (
  `chatroom_id`       CHAR(40)       NOT NULL,
  `index_date`        DATETIME       NOT NULL,
  `user_id`           CHAR(36)       NOT NULL,
  `chatroom_name`     VARCHAR(255)   NOT NULL,
  `message_platform`  VARCHAR(50)    NULL,
  `message_count`     INT            NULL,
  `index_time`        VARCHAR(50)    NULL,
  `llm_model`         VARCHAR(100)   NULL,
  `embed_model`       VARCHAR(100)   NULL,
  `llm_calls`         INT            NULL,
  `input_tokens`      INT            NULL,
  `output_tokens`     INT            NULL,
  `embed_calls`       INT            NULL,
  `embed_tokens`      INT            NULL,
  `total_tokens`      INT            NULL,
  `cost_usd`          DECIMAL(12, 6) NULL,
  `node_count`        INT            NULL,
  `edge_count`        INT            NULL,
  CONSTRAINT `PK_CHATROOM` PRIMARY KEY (`chatroom_id`, `index_date`, `user_id`),
  CONSTRAINT `FK_user_TO_chatroom`
    FOREIGN KEY (`user_id`) REFERENCES `user` (`user_id`)
    ON DELETE CASCADE
) ENGINE=InnoDB;

-- 채팅방과 무관한 인물 정보
CREATE TABLE IF NOT EXISTS `known_person` (
  `person_id`     CHAR(36)     NOT NULL,
  `user_id`       CHAR(36)     NOT NULL,
  `display_name`  VARCHAR(255) NOT NULL,
  `created_at`    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT `PK_KNOWN_PERSON` PRIMARY KEY (`person_id`),
  CONSTRAINT `UQ_known_person_user_name` UNIQUE (`user_id`, `display_name`),  -- 동명이인 불가
  CONSTRAINT `FK_user_TO_known_person`
    FOREIGN KEY (`user_id`) REFERENCES `user` (`user_id`)
    ON DELETE CASCADE
) ENGINE=InnoDB;

-- 채팅방 참여자
CREATE TABLE IF NOT EXISTS `chatroom_people` (
  `chatroom_people_id`    VARCHAR(255) NOT NULL,
  `chatroom_id`           CHAR(40)     NOT NULL,
  `index_date`            DATETIME     NOT NULL,
  `user_id`               CHAR(36)     NOT NULL,
  `chatroom_people_name`  VARCHAR(255) NULL,
  `message_count`         INT          NULL,
  `description`           TEXT         NULL,
  `short_bio`             TEXT         NULL,
  `person_id`             CHAR(36)     NULL,  -- 인물 정보 연결, 미연결이면 NULL
  CONSTRAINT `PK_CHATROOM_PEOPLE`
    PRIMARY KEY (`chatroom_people_id`, `chatroom_id`, `index_date`, `user_id`),
  CONSTRAINT `FK_chatroom_TO_chatroom_people`
    FOREIGN KEY (`chatroom_id`, `index_date`, `user_id`)
    REFERENCES `chatroom` (`chatroom_id`, `index_date`, `user_id`)
    ON DELETE CASCADE,
  CONSTRAINT `FK_known_person_TO_chatroom_people`
    FOREIGN KEY (`person_id`) REFERENCES `known_person` (`person_id`)
    ON DELETE SET NULL
) ENGINE=InnoDB;

-- 참여자 사이 관계
CREATE TABLE IF NOT EXISTS `chatroom_relationship` (
  `person_a`        VARCHAR(255) NOT NULL,
  `chatroom_id`     CHAR(40)     NOT NULL,
  `index_date`      DATETIME     NOT NULL,
  `user_id`         CHAR(36)     NOT NULL,
  `person_b`        VARCHAR(255) NOT NULL,
  `relation_label`  VARCHAR(100) NULL,
  `description`     TEXT         NULL,
  CONSTRAINT `PK_CHATROOM_RELATIONSHIP`
    PRIMARY KEY (`person_a`, `chatroom_id`, `index_date`, `user_id`, `person_b`),
  CONSTRAINT `FK_chatroom_people_TO_chatroom_relationship_a`
    FOREIGN KEY (`person_a`, `chatroom_id`, `index_date`, `user_id`)
    REFERENCES `chatroom_people` (`chatroom_people_id`, `chatroom_id`, `index_date`, `user_id`)
    ON DELETE CASCADE,
  CONSTRAINT `FK_chatroom_people_TO_chatroom_relationship_b`
    FOREIGN KEY (`person_b`, `chatroom_id`, `index_date`, `user_id`)
    REFERENCES `chatroom_people` (`chatroom_people_id`, `chatroom_id`, `index_date`, `user_id`)
    ON DELETE CASCADE
) ENGINE=InnoDB;

-- 날짜별 대화 블록
CREATE TABLE IF NOT EXISTS `message_block` (
  `block_id`           VARCHAR(255) NOT NULL,
  `chatroom_id`        CHAR(40)     NOT NULL,
  `index_date`         DATETIME     NOT NULL,
  `user_id`            CHAR(36)     NOT NULL,
  `block_date`         DATE         NULL,
  `message_count`      INT          NULL,
  `participant_count`  INT          NULL,
  `kg_tone`            VARCHAR(20)  NULL,
  `llm_tone`           VARCHAR(20)  NULL,
  `participant`        JSON         NULL,
  CONSTRAINT `PK_MESSAGE_BLOCK`
    PRIMARY KEY (`block_id`, `chatroom_id`, `index_date`, `user_id`),
  INDEX `IDX_message_block_date` (`chatroom_id`, `index_date`, `user_id`, `block_date`),
  CONSTRAINT `FK_chatroom_TO_message_block`
    FOREIGN KEY (`chatroom_id`, `index_date`, `user_id`)
    REFERENCES `chatroom` (`chatroom_id`, `index_date`, `user_id`)
    ON DELETE CASCADE
) ENGINE=InnoDB;

-- 블록별 참여자 발화 수
CREATE TABLE IF NOT EXISTS `participant` (
  `participant_name`  VARCHAR(255) NOT NULL,
  `block_id`          VARCHAR(255) NOT NULL,
  `chatroom_id`       CHAR(40)     NOT NULL,
  `index_date`        DATETIME     NOT NULL,
  `user_id`           CHAR(36)     NOT NULL,
  `sent_message`      INT          NULL,
  CONSTRAINT `PK_PARTICIPANT`
    PRIMARY KEY (`participant_name`, `block_id`, `chatroom_id`, `index_date`, `user_id`),
  CONSTRAINT `FK_message_block_TO_participant`
    FOREIGN KEY (`block_id`, `chatroom_id`, `index_date`, `user_id`)
    REFERENCES `message_block` (`block_id`, `chatroom_id`, `index_date`, `user_id`)
    ON DELETE CASCADE
) ENGINE=InnoDB;

-- 참여자별 키워드 언급 수
CREATE TABLE IF NOT EXISTS `message_keyword` (
  `keyword_name`      VARCHAR(100) NOT NULL,
  `participant_name`  VARCHAR(255) NOT NULL,
  `block_id`          VARCHAR(255) NOT NULL,
  `chatroom_id`       CHAR(40)     NOT NULL,
  `index_date`        DATETIME     NOT NULL,
  `user_id`           CHAR(36)     NOT NULL,
  `mention_count`     INT          NULL,
  CONSTRAINT `PK_MESSAGE_KEYWORD`
    PRIMARY KEY (`keyword_name`, `participant_name`, `block_id`, `chatroom_id`, `index_date`, `user_id`),
  CONSTRAINT `FK_participant_TO_message_keyword`
    FOREIGN KEY (`participant_name`, `block_id`, `chatroom_id`, `index_date`, `user_id`)
    REFERENCES `participant` (`participant_name`, `block_id`, `chatroom_id`, `index_date`, `user_id`)
    ON DELETE CASCADE
) ENGINE=InnoDB;

-- 월별, 연별 요약
CREATE TABLE IF NOT EXISTS `message_summarize` (
  `summarize_unit`      VARCHAR(20) NOT NULL,
  `summary_period`      VARCHAR(20) NOT NULL,
  `chatroom_id`         CHAR(40)    NOT NULL,
  `index_date`          DATETIME    NOT NULL,
  `user_id`             CHAR(36)    NOT NULL,
  `summarized_context`  TEXT        NULL,
  `contacts`            JSON        NULL,
  CONSTRAINT `PK_MESSAGE_SUMMARIZE`
    PRIMARY KEY (`summarize_unit`, `summary_period`, `chatroom_id`, `index_date`, `user_id`),
  CONSTRAINT `FK_chatroom_TO_message_summarize`
    FOREIGN KEY (`chatroom_id`, `index_date`, `user_id`)
    REFERENCES `chatroom` (`chatroom_id`, `index_date`, `user_id`)
    ON DELETE CASCADE
) ENGINE=InnoDB;

-- 월별, 연별 분위기
CREATE TABLE IF NOT EXISTS `message_mood` (
  `summary_period`    VARCHAR(20)   NOT NULL,
  `summary_unit`      VARCHAR(20)   NOT NULL,
  `chatroom_id`       CHAR(40)      NOT NULL,
  `index_date`        DATETIME      NOT NULL,
  `user_id`           CHAR(36)      NOT NULL,
  `mood_description`  TEXT          NULL,
  `mood_score`        DECIMAL(5, 2) NULL,
  CONSTRAINT `PK_MESSAGE_MOOD`
    PRIMARY KEY (`summary_period`, `summary_unit`, `chatroom_id`, `index_date`, `user_id`),
  CONSTRAINT `FK_chatroom_TO_message_mood`
    FOREIGN KEY (`chatroom_id`, `index_date`, `user_id`)
    REFERENCES `chatroom` (`chatroom_id`, `index_date`, `user_id`)
    ON DELETE CASCADE
) ENGINE=InnoDB;

-- 업로드한 사진 정보
CREATE TABLE IF NOT EXISTS `photo` (
  `photo_id`     CHAR(36)    NOT NULL,
  `user_id`      CHAR(36)    NOT NULL,
  `mime_type`    VARCHAR(50) NOT NULL,
  `file_size`    INT         NOT NULL,
  `file_hash`    CHAR(64)    NOT NULL,  -- SHA-256, 중복 업로드 방지
  `taken_at`     DATETIME    NULL,  -- EXIF 촬영일
  `uploaded_at`  DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `status`       ENUM('pending', 'processed', 'failed') NOT NULL DEFAULT 'pending',
  CONSTRAINT `PK_PHOTO` PRIMARY KEY (`photo_id`),
  CONSTRAINT `UQ_photo_user_hash` UNIQUE (`user_id`, `file_hash`),
  INDEX `IDX_photo_user_taken` (`user_id`, `taken_at`),
  CONSTRAINT `FK_user_TO_photo`
    FOREIGN KEY (`user_id`) REFERENCES `user` (`user_id`)
    ON DELETE CASCADE
) ENGINE=InnoDB;

-- 사진 원본과 썸네일
CREATE TABLE IF NOT EXISTS `photo_data` (
  `photo_id`   CHAR(36)   NOT NULL,
  `original`   LONGBLOB   NOT NULL,
  `thumbnail`  MEDIUMBLOB NULL,
  CONSTRAINT `PK_PHOTO_DATA` PRIMARY KEY (`photo_id`),
  CONSTRAINT `FK_photo_TO_photo_data`
    FOREIGN KEY (`photo_id`) REFERENCES `photo` (`photo_id`)
    ON DELETE CASCADE
) ENGINE=InnoDB;

-- 사진에서 찾은 얼굴
CREATE TABLE IF NOT EXISTS `photo_face` (
  `face_id`       CHAR(36)        NOT NULL,
  `photo_id`      CHAR(36)        NOT NULL,
  `bbox_x`        INT             NULL,
  `bbox_y`        INT             NULL,
  `bbox_w`        INT             NULL,
  `bbox_h`        INT             NULL,
  `embedding`     VARBINARY(2048) NOT NULL,  -- 128차원 float32
  `embed_model`   VARCHAR(100)    NOT NULL,
  `person_id`     CHAR(36)        NULL,  -- 미확인이면 NULL
  `match_status`  ENUM('unknown', 'auto', 'confirmed', 'rejected') NOT NULL DEFAULT 'unknown',
  `similarity`    DECIMAL(5, 4)   NULL,
  CONSTRAINT `PK_PHOTO_FACE` PRIMARY KEY (`face_id`),
  INDEX `IDX_photo_face_photo` (`photo_id`),
  INDEX `IDX_photo_face_person` (`person_id`, `match_status`),
  CONSTRAINT `FK_photo_TO_photo_face`
    FOREIGN KEY (`photo_id`) REFERENCES `photo` (`photo_id`)
    ON DELETE CASCADE,
  CONSTRAINT `FK_known_person_TO_photo_face`
    FOREIGN KEY (`person_id`) REFERENCES `known_person` (`person_id`)
    ON DELETE SET NULL
) ENGINE=InnoDB;
