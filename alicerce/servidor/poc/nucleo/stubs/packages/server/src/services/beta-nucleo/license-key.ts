// Stub Beta: o núcleo Apache-2.0 não tem licença enterprise. Nada aqui consulta licença.
import { db } from "@dokploy/server/db";
import { organization, organizationRole } from "@dokploy/server/db/schema";
import { and, eq } from "drizzle-orm";

export const hasValidLicense = async (_organizationId: string) => false;

export const resolveOrganizationDefaultRole = async (organizationId: string) => {
	const org = await db.query.organization.findFirst({
		where: eq(organization.id, organizationId),
		columns: { defaultRole: true },
	});
	const r = org?.defaultRole;
	return r === "admin" ? "admin" : "member";
};
// mantém o import usado em tipos de outros módulos
export type _Unused = typeof organizationRole | typeof and;
