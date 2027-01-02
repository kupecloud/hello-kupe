import { runInNewContext } from "node:vm";
import { describe, expect, it } from "vitest";
import { resolveTheme, themeBootstrap } from "./theme";

describe("theme preferences", () => {
  it("gives the embed's requested theme priority over the standalone choice", () => {
    expect(
      resolveTheme({ embedded: true, requested: "light", saved: "dark" }),
    ).toBe("light");
    expect(
      resolveTheme({ embedded: true, requested: "dark", saved: "light" }),
    ).toBe("dark");
  });

  it("keeps the standalone choice independent of the embed URL", () => {
    expect(
      resolveTheme({ embedded: false, requested: "dark", saved: "light" }),
    ).toBe("light");
    expect(
      resolveTheme({ embedded: false, requested: null, saved: "dark" }),
    ).toBe("dark");
  });

  it("is light for absent or invalid choices", () => {
    expect(
      resolveTheme({ embedded: false, requested: null, saved: "invalid" }),
    ).toBe("light");
    expect(
      resolveTheme({ embedded: true, requested: "invalid", saved: "dark" }),
    ).toBe("light");
  });

  // Every case runs on a device set to dark: only a choice may select dark.
  it.each([
    {
      path: "/",
      search: "",
      saved: null,
      blocked: false,
      expected: "light",
    },
    {
      path: "/",
      search: "?theme=dark",
      saved: null,
      blocked: false,
      expected: "light",
    },
    {
      path: "/",
      search: "",
      saved: "invalid",
      blocked: false,
      expected: "light",
    },
    {
      path: "/",
      search: "",
      saved: null,
      blocked: true,
      expected: "light",
    },
    {
      path: "/",
      search: "",
      saved: "dark",
      blocked: false,
      expected: "dark",
    },
    {
      path: "/",
      search: "",
      saved: "light",
      blocked: false,
      expected: "light",
    },
    {
      path: "/embed/",
      search: "?theme=light",
      saved: "dark",
      blocked: false,
      expected: "light",
    },
    {
      path: "/embed/",
      search: "?theme=dark",
      saved: null,
      blocked: true,
      expected: "dark",
    },
    {
      path: "/embed/",
      search: "",
      saved: "dark",
      blocked: false,
      expected: "light",
    },
    {
      path: "/embed/",
      search: "?theme=invalid",
      saved: null,
      blocked: false,
      expected: "light",
    },
  ])(
    "sets the initial palette before hydration: path=$path search=$search saved=$saved",
    ({ path, search, saved, blocked, expected }) => {
      const root = {
        dataset: {} as Record<string, string>,
        style: {} as Record<string, string>,
      };
      runInNewContext(themeBootstrap, {
        location: { pathname: path, search },
        URLSearchParams,
        document: { documentElement: root },
        localStorage: {
          getItem: () => {
            if (blocked) throw new Error("Storage blocked");
            return saved;
          },
        },
        matchMedia: () => ({ matches: true }),
      });
      expect(root.dataset.theme).toBe(expected);
      expect(root.style.colorScheme).toBe(expected);
    },
  );
});
