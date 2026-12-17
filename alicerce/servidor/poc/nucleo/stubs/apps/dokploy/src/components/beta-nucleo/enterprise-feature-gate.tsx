"use client";
import type { ReactNode } from "react";
const Aviso = () => (
	<p className="text-sm text-muted-foreground">
		Recurso indisponível no núcleo Apache-2.0 do Dokploy.
	</p>
);
export const EnterpriseFeatureLocked = (_p: Record<string, unknown>) => <Aviso />;
export const EnterpriseFeatureGate = (_p: { children?: ReactNode } & Record<string, unknown>) => <Aviso />;
