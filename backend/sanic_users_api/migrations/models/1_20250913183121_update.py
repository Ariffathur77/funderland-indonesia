from tortoise import BaseDBAsyncClient


async def upgrade(db: BaseDBAsyncClient) -> str:
    return """
        ALTER TABLE "user" ADD "location_id" INT;
        ALTER TABLE "user" ADD "code" VARCHAR(100);
        ALTER TABLE "user" ADD "password" VARCHAR(255) NOT NULL;
        ALTER TABLE "user" ADD "username" VARCHAR(100) NOT NULL;
        CREATE UNIQUE INDEX "uid_user_usernam_9987ab" ON "user" ("username");"""


async def downgrade(db: BaseDBAsyncClient) -> str:
    return """
        DROP INDEX IF EXISTS "uid_user_usernam_9987ab";
        ALTER TABLE "user" DROP COLUMN "location_id";
        ALTER TABLE "user" DROP COLUMN "code";
        ALTER TABLE "user" DROP COLUMN "password";
        ALTER TABLE "user" DROP COLUMN "username";"""
