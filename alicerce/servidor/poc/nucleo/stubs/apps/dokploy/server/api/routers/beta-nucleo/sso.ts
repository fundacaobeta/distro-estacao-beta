import { createTRPCRouter, publicProcedure } from "@/server/api/trpc";
export const ssoRouter = createTRPCRouter({
	showSignInWithSSO: publicProcedure.query(async () => false),
});
