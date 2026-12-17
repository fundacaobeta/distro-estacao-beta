import { TRPCError } from "@trpc/server";
import { z } from "zod";
import { createTRPCRouter, protectedProcedure } from "@/server/api/trpc";
const indisponivel = () => {
	throw new TRPCError({ code: "FORBIDDEN", message: "Indisponível no núcleo Apache-2.0" });
};
export const forwardAuthRouter = createTRPCRouter({
	status: protectedProcedure.input(z.any()).query(async () => null),
	enable: protectedProcedure.input(z.any()).mutation(indisponivel),
	disable: protectedProcedure.input(z.any()).mutation(indisponivel),
	setAllowlist: protectedProcedure.input(z.any()).mutation(indisponivel),
	setPreviewEnabled: protectedProcedure.input(z.any()).mutation(indisponivel),
});
