// 智宿管家 核心数据模型

// 设备状态
export interface DeviceState {
  id: string;
  name: string;
  on?: boolean;              // 灯 / 空调 / 插座 是否开启
  brightness?: number;       // 灯亮度 0-100
  mode?: 'cool' | 'fan' | 'heat'; // 空调模式
  targetTemp?: number;       // 空调设定温度 16-30
  speed?: 'low' | 'mid' | 'high'; // 空调风速
  openPercent?: number;      // 窗帘开合度 0-100
  locked?: boolean;          // 门锁是否上锁
}

// 环境数据（由 Mock 传感器提供）
export interface Environment {
  temp: number;
  humidity: number;
  light: number;
}

// 规则条件（多条之间为 AND 关系）
export interface Condition {
  metric: 'temp' | 'humidity' | 'light';
  operator: '>' | '<' | '=';
  threshold: number;
}

// 规则 / 情景动作
export interface Action {
  deviceId: string;
  action: string;
  value?: number | string | boolean;
}

// 自动联动规则
export interface Rule {
  id: string;
  name: string;
  enabled: boolean;
  conditions: Condition[];
  actions: Action[];
}

// 情景模式
export interface Scene {
  id: string;
  name: string;
  actions: Action[];
}

// 联动日志
export interface LogEntry {
  id: string;
  time: string;
  source: string;
  message: string;
  result: string;
}

// 默认可控设备（门锁初始为解锁）
export function defaultDevices(): DeviceState[] {
  return [
    { id: 'light', name: '照明灯', on: false, brightness: 60 },
    { id: 'aircon', name: '空调', on: false, mode: 'cool', targetTemp: 26, speed: 'low' },
    { id: 'curtain', name: '窗帘', openPercent: 50 },
    { id: 'door', name: '智能门锁', locked: false },
    { id: 'socket', name: '智能插座', on: false }
  ];
}

// 默认环境数据
export function defaultEnvironment(): Environment {
  return { temp: 26, humidity: 55, light: 60 };
}

// 预置自动联动规则
export function defaultRules(): Rule[] {
  return [
    {
      id: 'rule_high_temp',
      name: '高温自动制冷',
      enabled: true,
      conditions: [{ metric: 'temp', operator: '>', threshold: 28 }],
      actions: [
        { deviceId: 'aircon', action: 'on', value: true },
        { deviceId: 'aircon', action: 'mode', value: 'cool' },
        { deviceId: 'aircon', action: 'targetTemp', value: 26 }
      ]
    },
    {
      id: 'rule_temp_drop',
      name: '降温后关闭空调',
      enabled: true,
      conditions: [{ metric: 'temp', operator: '<', threshold: 26 }],
      actions: [{ deviceId: 'aircon', action: 'on', value: false }]
    },
    {
      id: 'rule_dark_light',
      name: '暗光自动开灯',
      enabled: true,
      conditions: [{ metric: 'light', operator: '<', threshold: 30 }],
      actions: [{ deviceId: 'light', action: 'on', value: true }]
    },
    {
      id: 'rule_bright_light',
      name: '明亮后关闭灯',
      enabled: true,
      conditions: [{ metric: 'light', operator: '>', threshold: 70 }],
      actions: [{ deviceId: 'light', action: 'on', value: false }]
    },
    {
      id: 'rule_high_humidity',
      name: '高湿送风除湿',
      enabled: true,
      conditions: [{ metric: 'humidity', operator: '>', threshold: 70 }],
      actions: [
        { deviceId: 'aircon', action: 'on', value: true },
        { deviceId: 'aircon', action: 'mode', value: 'fan' }
      ]
    }
  ];
}

// 预置情景模式
export function defaultScenes(): Scene[] {
  return [
    {
      id: 'scene_morning',
      name: '晨起',
      actions: [
        { deviceId: 'light', action: 'on', value: true },
        { deviceId: 'light', action: 'brightness', value: 80 },
        { deviceId: 'curtain', action: 'openPercent', value: 100 },
        { deviceId: 'door', action: 'locked', value: false }
      ]
    },
    {
      id: 'scene_study',
      name: '学习',
      actions: [
        { deviceId: 'light', action: 'on', value: true },
        { deviceId: 'light', action: 'brightness', value: 60 },
        { deviceId: 'curtain', action: 'openPercent', value: 50 },
        { deviceId: 'aircon', action: 'on', value: true },
        { deviceId: 'aircon', action: 'mode', value: 'cool' },
        { deviceId: 'aircon', action: 'targetTemp', value: 26 },
        { deviceId: 'aircon', action: 'speed', value: 'low' }
      ]
    },
    {
      id: 'scene_sleep',
      name: '就寝',
      actions: [
        { deviceId: 'light', action: 'on', value: false },
        { deviceId: 'curtain', action: 'openPercent', value: 0 },
        { deviceId: 'door', action: 'locked', value: true }
      ]
    },
    {
      id: 'scene_away',
      name: '离家',
      actions: [
        { deviceId: 'light', action: 'on', value: false },
        { deviceId: 'aircon', action: 'on', value: false },
        { deviceId: 'socket', action: 'on', value: false },
        { deviceId: 'curtain', action: 'openPercent', value: 0 },
        { deviceId: 'door', action: 'locked', value: true }
      ]
    }
  ];
}
