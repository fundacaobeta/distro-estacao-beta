import { createTRPCRouter, publicProcedure } from "@/server/api/trpc";
export const whitelabelingRouter = createTRPCRouter({
	get: publicProcedure.query(async () => null),
	getPublic: publicProcedure.query(async () => null),
});
