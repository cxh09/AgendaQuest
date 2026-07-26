import { Laptop, Moon, Sun } from "lucide-react"

import { useTheme } from "@/components/theme-provider"
import { Tabs, TabsList, TabsTrigger } from "@/components/ui/tabs"

export function ThemeMenu() {
  const { theme, setTheme } = useTheme()

  return (
    <Tabs
      value={theme}
      onValueChange={(value) => {
        if (value === "light" || value === "dark" || value === "system") {
          setTheme(value)
        }
      }}
    >
      <TabsList aria-label="显示主题">
        <TabsTrigger value="light" aria-label="浅色主题">
          <Sun data-icon="inline-start" aria-hidden="true" />
          浅色
        </TabsTrigger>
        <TabsTrigger value="dark" aria-label="深色主题">
          <Moon data-icon="inline-start" aria-hidden="true" />
          深色
        </TabsTrigger>
        <TabsTrigger value="system" aria-label="跟随系统主题">
          <Laptop data-icon="inline-start" aria-hidden="true" />
          跟随系统
        </TabsTrigger>
      </TabsList>
    </Tabs>
  )
}
