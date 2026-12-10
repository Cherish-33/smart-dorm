import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import {
  DeviceState, Environment, Rule, Scene, LogEntry, Action, Condition,
  defaultDevices, defaultEnvironment, defaultRules, defaultScenes
} from '../model/Models';

const PREF_STORE = 'smart_dorm_store';
const KEY_DEVICES = 'devices';
const KEY_ENV = 'env';
const KEY_RULES = 'rules';
const KEY_SCENES = 'scenes';
const KEY_LOGS = 'logs';
const MAX_LOGS = 50;

function clamp(value: number, min: number, max: number): number {
  return Math.min(Math.max(value, min), max);
}

function nowTime(): string {
  const d = new Date();
  const pad = (n: number): string => n < 10 ? `0${n}` : `${n}`;
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ` +
    `${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`;
}

export class DataManager {
  private static instance: DataManager;

  devices: DeviceState[] = [];
  env: Environment = defaultEnvironment();
  rules: Rule[] = [];
  scenes: Scene[] = [];
  logs: LogEntry[] = [];

  private context: common.UIAbilityContext | null = null;

  static getInstance(): DataManager {
    if (!DataManager.instance) {
      DataManager.instance = new DataManager();
    }
    return DataManager.instance;
  }

  // 初始化：从 Preferences 加载，无历史数据则写入默认值
  async init(context: common.UIAbilityContext): Promise<void> {
    this.context = context;
    await this.loadAll();
  }

  private resetDefaults(): void {
    this.devices = defaultDevices();
    this.env = defaultEnvironment();
    this.rules = defaultRules();
    this.scenes = defaultScenes();
    this.logs = [];
  }

  // 从持久化加载全部数据
  async loadAll(): Promise<void> {
    if (!this.context) {
      this.resetDefaults();
      return;
    }
    try {
      const store = await preferences.getPreferences(this.context, PREF_STORE);
      const devicesStr = await store.get(KEY_DEVICES, '') as string;
      const envStr = await store.get(KEY_ENV, '') as string;
      const rulesStr = await store.get(KEY_RULES, '') as string;
      const scenesStr = await store.get(KEY_SCENES, '') as string;
      const logsStr = await store.get(KEY_LOGS, '') as string;

      this.devices = devicesStr ? JSON.parse(devicesStr) as DeviceState[] : defaultDevices();
      this.env = envStr ? JSON.parse(envStr) as Environment : defaultEnvironment();
      this.rules = rulesStr ? JSON.parse(rulesStr) as Rule[] : defaultRules();
      this.scenes = scenesStr ? JSON.parse(scenesStr) as Scene[] : defaultScenes();
      this.logs = logsStr ? JSON.parse(logsStr) as LogEntry[] : [];
    } catch (e) {
      this.resetDefaults();
    }
  }

  // 保存全部数据到持久化
  async saveAll(): Promise<void> {
    if (!this.context) {
      return;
    }
    const store = await preferences.getPreferences(this.context, PREF_STORE);
    await store.put(KEY_DEVICES, JSON.stringify(this.devices));
    await store.put(KEY_ENV, JSON.stringify(this.env));
    await store.put(KEY_RULES, JSON.stringify(this.rules));
    await store.put(KEY_SCENES, JSON.stringify(this.scenes));
    await store.put(KEY_LOGS, JSON.stringify(this.logs));
    await store.flush();
  }

  // ---------- 设备 ----------

  getDevices(): DeviceState[] {
    return this.devices;
  }

  updateDevice(deviceId: string, patch: Partial<DeviceState>): void {
    const device = this.devices.find((d: DeviceState) => d.id === deviceId);
    if (!device) {
      return;
    }
    if (patch.on !== undefined) {
      device.on = patch.on;
    }
    if (patch.brightness !== undefined) {
      device.brightness = patch.brightness;
    }
    if (patch.mode !== undefined) {
      device.mode = patch.mode;
    }
    if (patch.targetTemp !== undefined) {
      device.targetTemp = patch.targetTemp;
    }
    if (patch.speed !== undefined) {
      device.speed = patch.speed;
    }
    if (patch.openPercent !== undefined) {
      device.openPercent = patch.openPercent;
    }
    if (patch.locked !== undefined) {
      device.locked = patch.locked;
    }
  }

  // 执行单个动作，返回可读描述
  applyAction(action: Action): string {
    const device = this.devices.find((d: DeviceState) => d.id === action.deviceId);
    if (!device) {
      return `未找到设备 ${action.deviceId}`;
    }
    const value = action.value;
    switch (action.action) {
      case 'on':
        device.on = value as boolean;
        return `${device.name} ${value ? '开启' : '关闭'}`;
      case 'brightness':
        device.brightness = clamp(value as number, 0, 100);
        return `${device.name} 亮度设为 ${device.brightness}%`;
      case 'mode':
        device.mode = value as 'cool' | 'fan' | 'heat';
        return `${device.name} 切换为 ${this.modeText(device.mode)}`;
      case 'targetTemp':
        device.targetTemp = clamp(value as number, 16, 30);
        return `${device.name} 温度设为 ${device.targetTemp}℃`;
      case 'speed':
        device.speed = value as 'low' | 'mid' | 'high';
        return `${device.name} 风速设为 ${this.speedText(device.speed)}`;
      case 'openPercent':
        device.openPercent = clamp(value as number, 0, 100);
        return `${device.name} 开合度设为 ${device.openPercent}%`;
      case 'locked':
        device.locked = value as boolean;
        return `${device.name} ${value ? '上锁' : '解锁'}`;
      default:
        return `${device.name} 执行 ${action.action}`;
    }
  }

  private modeText(mode: 'cool' | 'fan' | 'heat'): string {
    if (mode === 'cool') {
      return '制冷';
    }
    if (mode === 'fan') {
      return '送风';
    }
    return '制热';
  }

  private speedText(speed: 'low' | 'mid' | 'high'): string {
    if (speed === 'low') {
      return '低风';
    }
    if (speed === 'mid') {
      return '中风';
    }
    return '高风';
  }

  // ---------- 规则 ----------

  getRules(): Rule[] {
    return this.rules;
  }

  addRule(rule: Rule): void {
    this.rules.push(rule);
  }

  updateRule(rule: Rule): void {
    const index = this.rules.findIndex((r: Rule) => r.id === rule.id);
    if (index >= 0) {
      this.rules[index] = rule;
    }
  }

  deleteRule(ruleId: string): void {
    this.rules = this.rules.filter((r: Rule) => r.id !== ruleId);
  }

  toggleRule(ruleId: string): void {
    const rule = this.rules.find((r: Rule) => r.id === ruleId);
    if (rule) {
      rule.enabled = !rule.enabled;
    }
  }

  // 判断单条条件是否满足
  private matchCondition(cond: Condition): boolean {
    let current: number = 0;
    if (cond.metric === 'temp') {
      current = this.env.temp;
    } else if (cond.metric === 'humidity') {
      current = this.env.humidity;
    } else {
      current = this.env.light;
    }
    if (cond.operator === '>') {
      return current > cond.threshold;
    }
    if (cond.operator === '<') {
      return current < cond.threshold;
    }
    return current === cond.threshold;
  }

  // 规则引擎：评估启用中的规则，命中则执行动作并写日志
  evaluate(): number {
    let hitCount = 0;
    for (const rule of this.rules) {
      if (!rule.enabled) {
        continue;
      }
      const allMatch = rule.conditions.every((c: Condition) => this.matchCondition(c));
      if (!allMatch) {
        continue;
      }
      const descriptions: string[] = [];
      for (const action of rule.actions) {
        descriptions.push(this.applyAction(action));
      }
      this.addLog({
        id: `log_${Date.now()}_${hitCount}`,
        time: nowTime(),
        source: rule.name,
        message: descriptions.join('；'),
        result: '已执行'
      });
      hitCount++;
    }
    return hitCount;
  }

  // ---------- 情景 ----------

  getScenes(): Scene[] {
    return this.scenes;
  }

  applyScene(sceneId: string): void {
    const scene = this.scenes.find((s: Scene) => s.id === sceneId);
    if (!scene) {
      return;
    }
    const descriptions: string[] = [];
    for (const action of scene.actions) {
      descriptions.push(this.applyAction(action));
    }
    this.addLog({
      id: `log_${Date.now()}`,
      time: nowTime(),
      source: scene.name,
      message: descriptions.join('；'),
      result: '已执行'
    });
  }

  // ---------- 日志 ----------

  getLogs(): LogEntry[] {
    return this.logs;
  }

  addLog(entry: LogEntry): void {
    this.logs.unshift(entry);
    if (this.logs.length > MAX_LOGS) {
      this.logs = this.logs.slice(0, MAX_LOGS);
    }
  }

  // Mock 环境数据定时波动（不接入真实硬件）
  mockEnvTick(): void {
    const drift = (value: number, step: number, min: number, max: number): number => {
      const next = value + (Math.random() * 2 - 1) * step;
      return Math.round(clamp(next, min, max) * 10) / 10;
    };
    this.env.temp = drift(this.env.temp, 1.2, 20, 32);
    this.env.humidity = drift(this.env.humidity, 2.0, 40, 80);
    this.env.light = drift(this.env.light, 4.0, 20, 90);
  }
}
